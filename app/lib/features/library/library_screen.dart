import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/data/flashcard_store.dart';
import '../../core/data/learner_store.dart';
import '../../core/data/library_repository.dart';
import '../../core/models/story.dart';
import '../../core/theme/theme.dart';
import '../common/cefr_stamp.dart';
import '../common/gild.dart';
import '../guide/guide_avatar.dart';
import '../progress/progress_screen.dart';
import '../quiz/quiz_screen.dart' show QuizExit;
import '../reader/reader_screen.dart';
import '../settings/settings_screen.dart';
import 'archived_screen.dart';
import 'library_order.dart';
import 'your_week_card.dart';

/// Library list. Progress lives here, never inside the reader. Stories ship with the app.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, this.openReader});

  /// Opens a story in the reader. Defaults to pushing [ReaderScreen]; tests inject a recorder.
  final Future<void> Function(BuildContext context, String storyId)? openReader;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  late final Future<List<StorySummary>> _index = context.read<LibraryRepository>().index();

  /// What the list last showed, for picking the next story after a quiz.
  List<StorySummary> _library = const [];

  Future<void> _open(String id) async {
    if (!mounted) return;
    final open = widget.openReader;
    if (open != null) return open(context, id);
    final here = _library.where((s) => s.id == id).firstOrNull;
    final episode = here == null ? null : nextEpisode(_library, here);
    final exit = await Navigator.push<Object?>(
        context, MaterialPageRoute(builder: (_) => ReaderScreen(storyId: id, nextEpisodeId: episode?.id)));
    if (!mounted) return;
    if (exit == QuizExit.next) await _openNext(after: id);
    if (exit == QuizExit.continueSeries && episode != null) await _open(episode.id);
  }

  /// "Next story" from the quiz: the unread story closest to the learner's level.
  Future<void> _openNext({required String after}) async {
    final learner = context.read<LearnerStore>();
    final skip = {...learner.archivedIds, ...learner.hiddenIds};
    final next = nextStory([for (final s in _library) if (!skip.contains(s.id)) s], learner.finishedIds, learner.level,
        current: after);
    if (next == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('You’ve read every story here. New stories come with app updates.')));
      return;
    }
    await _open(next.id);
  }

  /// Delete from the menu, after a confirmation: the story is hidden for good on this phone.
  Future<bool> _confirmDelete(StorySummary s) async {
    final learner = context.read<LearnerStore>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete “${s.titleEn}”?'),
        content: const Text('This story will be removed from your library on this phone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
          TextButton(
              key: const Key('confirm-delete'), onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return false;
    await learner.hideStory(s.id);
    return true;
  }

  /// The card's ⋮ menu.
  Future<void> _onMenu(StorySummary s, StoryMenuChoice choice) async {
    final learner = context.read<LearnerStore>();
    switch (choice) {
      case StoryMenuChoice.delete:
        await _confirmDelete(s);
      case StoryMenuChoice.unarchive:
        await learner.setArchived(s.id, false);
      case StoryMenuChoice.archive:
        await learner.setArchived(s.id, true);
        if (!mounted) return;
        final messenger = ScaffoldMessenger.of(context);
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(SnackBar(
          content: Text('Archived “${s.titleEn}”.'),
          // A message with Undo would otherwise stay until tapped; let it go after the usual few seconds.
          persist: false,
          action: SnackBarAction(label: 'Undo', onPressed: () => learner.setArchived(s.id, false)),
        ));
    }
  }

  Future<void> _openArchived() {
    ScaffoldMessenger.of(context).hideCurrentSnackBar(); // a library message doesn't follow onto the new screen
    return Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ArchivedScreen(stories: _library, onOpen: _open, onDelete: _confirmDelete),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final learner = context.watch<LearnerStore>();
    final finished = learner.finishedIds;
    final archived = learner.archivedIds;
    final sort = learner.librarySort;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Deutsch'),
        actions: [
          PopupMenuButton<LibrarySort>(
            key: const Key('sort'),
            icon: const Icon(Icons.sort),
            tooltip: 'Sort stories',
            onSelected: learner.setLibrarySort,
            itemBuilder: (_) => [
              for (final (v, label) in const [
                (LibrarySort.unreadFirst, 'Unread first'),
                (LibrarySort.newest, 'Newest first'),
                (LibrarySort.level, 'By level'),
              ])
                CheckedPopupMenuItem(value: v, checked: v == sort, child: Text(label)),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: 'Settings',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: FutureBuilder<List<StorySummary>>(
        future: _index,
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final hidden = learner.hiddenIds;
          _library = [for (final s in snap.data!) if (!hidden.contains(s.id)) s];
          // Archived stories leave the main list; "Archived (n)" at the bottom opens them.
          final stories = orderStories([for (final s in _library) if (!archived.contains(s.id)) s], sort, finished);
          final archivedCount = _library.where((s) => archived.contains(s.id)).length;
          // Continue reading: the story last opened, not yet finished, and scrolled into.
          final cid = learner.continueId;
          final resume = cid == null || finished.contains(cid) || archived.contains(cid) || learner.readOffset(cid) <= 0
              ? null
              : _library.where((s) => s.id == cid).firstOrNull;
          StoryStatus status(StorySummary s) => StoryStatus(
                read: finished.contains(s.id),
                reading: resume?.id == s.id,
                quizCorrect: learner.quizScores[s.id],
                quizTotal: learner.quizTotals[s.id],
              );
          return ListView(
            padding: const EdgeInsets.fromLTRB(Space.x4, Space.x4, Space.x4, Space.x6),
            children: [
              const GuideAvatar(
                  size: AvatarSize.inline, pose: GuidePose.reading, line: 'What shall we read today?', panel: false),
              const SizedBox(height: Space.x2),
              ProgressLine(
                storiesThisWeek: learner.storiesThisWeek,
                goal: learner.weeklyGoal,
                wordsKnown: context.watch<FlashcardStore?>()?.knownWords.length ?? 0,
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProgressScreen())),
              ),
              const YourWeekCard(),
              const SizedBox(height: Space.x3),
              if (resume != null) ...[
                const SectionHeading('Continue reading'),
                const SizedBox(height: Space.x2),
                StoryCard(
                  key: const Key('continue'),
                  featured: true,
                  s: resume,
                  status: status(resume),
                  onTap: () => _open(resume.id),
                ),
                const SizedBox(height: Space.x3),
              ],
              for (final s in stories)
                StoryCard(
                  s: s,
                  status: status(s),
                  onTap: () => _open(s.id),
                  onMenu: (choice) => _onMenu(s, choice),
                ),
              if (archivedCount > 0) ...[
                const SizedBox(height: Space.x2),
                ListTile(
                  key: const Key('archived-row'),
                  contentPadding: const EdgeInsets.symmetric(horizontal: Space.x1),
                  leading: Icon(Icons.inventory_2_outlined, color: context.dc.inkMuted),
                  title: Text('Archived ($archivedCount)'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _openArchived,
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// What the library shows about a story the learner has met.
class StoryStatus {
  const StoryStatus({this.read = false, this.reading = false, this.quizCorrect, this.quizTotal});
  final bool read, reading;
  final int? quizCorrect, quizTotal;

  /// "Quiz 2/3"; scores saved before totals were kept show as "Quiz done".
  String? get quiz => quizCorrect == null ? null : (quizTotal == null ? 'Quiz done' : 'Quiz $quizCorrect/$quizTotal');
  String? get quizSpoken =>
      quizCorrect == null ? null : (quizTotal == null ? 'quiz done' : 'quiz $quizCorrect of $quizTotal');
}

/// One quiet line in the library header that opens the progress screen. Never a streak or a warning.
class ProgressLine extends StatelessWidget {
  const ProgressLine(
      {super.key, required this.storiesThisWeek, required this.goal, required this.wordsKnown, required this.onTap});
  final int storiesThisWeek, goal, wordsKnown;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dc;
    return Semantics(
      button: true,
      label: 'Progress: $storiesThisWeek of $goal stories this week, ${wordsKnown == 1 ? '1 word' : '$wordsKnown words'} known',
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        key: const Key('progress-line'),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Sizes.touchTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.x1),
            child: Row(children: [
              Expanded(
                child: Text('$storiesThisWeek of $goal this week · ${wordsKnown == 1 ? '1 word' : '$wordsKnown words'} known',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(color: c.inkMuted)),
              ),
              Icon(Icons.chevron_right, size: Sizes.iconMd, color: c.inkMuted),
            ]),
          ),
        ),
      ),
    );
  }
}

/// One story in a list: title, English title, level and status. Shared with the archived screen.
class StoryCard extends StatelessWidget {
  const StoryCard(
      {super.key,
      required this.s,
      required this.status,
      required this.onTap,
      this.onMenu,
      this.archived = false,
      this.featured = false});
  final StorySummary s;
  final StoryStatus status;
  final VoidCallback onTap;

  /// The ⋮ menu in the top-right corner: Archive (Unarchive when [archived]) and Delete. None when null.
  final void Function(StoryMenuChoice choice)? onMenu;
  final bool archived;

  /// The Continue reading card: the only card with a gold edge.
  final bool featured;

  @override
  Widget build(BuildContext context) {
    final c = context.dc;
    final t = Theme.of(context).textTheme;
    final title = s.title;
    // One label for the whole row, so a screen reader reads it as one line. The ⋮ button sits outside it.
    final label = [
      '$title, ${s.titleEn}, ${cefrLabel(s.level)}',
      if (status.read) 'read',
      if (status.reading) 'reading',
      if (status.quizSpoken != null) status.quizSpoken!,
    ].join(', ');
    // The meta line: the status in words, quiet, never a badge. Jade once the story is read.
    final tag = context.type.tag;
    final metaColour = status.read ? c.success : c.inkMuted;
    final meta = <Widget>[
      if (status.read)
        Text('Read', key: const ValueKey('status-read'), style: tag.copyWith(color: metaColour))
      else if (status.reading)
        Text('Reading', key: const ValueKey('status-reading'), style: tag.copyWith(color: metaColour))
      else if (status.quiz == null)
        Text('New', key: const ValueKey('status-unread'), style: tag.copyWith(color: metaColour)),
      if (status.quiz != null) Text(status.quiz!, style: tag.copyWith(color: metaColour)),
    ];
    final menu = onMenu;
    // A flat panel, no outline (9 Dec 2026). Continue reading is the raised panel with a gold-leaf edge.
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.x1_5),
      child: GildedPanel(
        key: ValueKey(featured ? 'row-featured' : 'row-plain'),
        color: featured ? c.surfaceRaised : c.surface,
        leftEdge: featured,
        child: Row(children: [
          Expanded(
            child: Semantics(
              button: true,
              label: label,
              onTap: onTap,
              excludeSemantics: true,
              child: InkWell(
                onTap: onTap,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(Space.x3_5, Space.x3, menu == null ? Space.x3 : Space.x1, Space.x3),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(title, style: context.type.option.copyWith(color: c.ink)),
                        Text(s.titleEn, style: t.bodyMedium?.copyWith(color: c.inkMuted)),
                        if (meta.isNotEmpty) ...[
                          const SizedBox(height: Space.x0_5),
                          Wrap(spacing: Space.x1_5, runSpacing: Space.x0_5, children: [
                            for (var i = 0; i < meta.length; i++) ...[
                              if (i > 0) Text('·', style: tag.copyWith(color: metaColour)),
                              meta[i],
                            ],
                          ]),
                        ],
                      ]),
                    ),
                    const SizedBox(width: Space.x3),
                    CefrStamp(level: cefrLabel(s.level), size: Sizes.stampSmall),
                  ]),
                ),
              ),
            ),
          ),
          if (menu != null)
            PopupMenuButton<StoryMenuChoice>(
              key: ValueKey('menu-${s.id}'),
              icon: Icon(Icons.more_vert, color: c.inkMuted),
              tooltip: 'More options for ${s.titleEn}',
              onSelected: menu,
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: archived ? StoryMenuChoice.unarchive : StoryMenuChoice.archive,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(archived ? Icons.unarchive_outlined : Icons.archive_outlined),
                    title: Text(archived ? 'Unarchive' : 'Archive'),
                  ),
                ),
                const PopupMenuItem(
                  value: StoryMenuChoice.delete,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.delete_outline),
                    title: Text('Delete'),
                  ),
                ),
              ],
            ),
        ]),
      ),
    );
  }
}
