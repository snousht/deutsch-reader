import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/data/flashcard_store.dart';
import '../../core/data/a1_deck.dart';
import '../../core/data/learner_store.dart';
import '../../core/data/library_repository.dart';
import '../../core/data/progress_stats.dart';
import '../../core/models/story.dart';
import '../../core/theme/theme.dart';
import '../guide/guide_avatar.dart';

/// A quiet progress page: this week against the learner's own goal, flashcards, stories, words
/// and the months. No streaks, no countdowns, no warnings (DESIGN-SYSTEM.md, "Never guilt").
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key, this.loadDeck, this.loadLevels});

  /// Loads the A1 deck for coverage and the deck bars; tests pass a small one.
  final Future<List<FlashCard>> Function()? loadDeck;

  /// Story id to level (1 = A1, 2 = A2), for stories by level. By default from the library;
  /// tests pass a map.
  final Future<Map<String, int>> Function()? loadLevels;

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  List<FlashCard>? _deck;
  Map<String, int>? _levels;

  @override
  void initState() {
    super.initState();
    (widget.loadDeck ?? A1Deck.load)().then((d) {
      if (mounted) setState(() => _deck = d);
    });
    final library = context.read<LibraryRepository?>();
    (widget.loadLevels ?? () => _levelsFrom(library))().then((l) {
      if (mounted) setState(() => _levels = l);
    });
  }

  static Future<Map<String, int>> _levelsFrom(LibraryRepository? library) async {
    final out = <String, int>{};
    Future<void> add(Future<List<StorySummary>> Function() list) async {
      try {
        for (final s in await list()) {
          out[s.id] = s.level;
        }
      } catch (_) {} // a library that can't be read leaves its stories out of the levels
    }

    if (library != null) await add(library.index);
    return out;
  }

  static const _monthNames = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  /// One line per month, newest first: the saved snapshot (this month uses today's figures),
  /// the minutes read in it and its flashcard reviews.
  List<({String key, String title, String line})> _months(
      LearnerStore learner, int known, int? cover, Map<String, int> reviews) {
    final now = LearnerStore.now();
    final thisMonth = LearnerStore.monthKey(now);
    final saved = learner.monthly;
    final keys = {
      ...saved.keys,
      for (final d in learner.readingSeconds.keys) if (d.length >= 7) d.substring(0, 7),
      ...reviews.keys,
      thisMonth,
    }.toList()
      ..sort((a, b) => b.compareTo(a));
    return [
      for (final k in keys)
        () {
          final s = k == thisMonth ? {'known': known, if (cover != null) 'cover': cover} : (saved[k] ?? const <String, int>{});
          final r = reviews[k] ?? 0;
          final parts = [
            if (s['known'] != null) s['known'] == 1 ? '1 word known' : '${s['known']} words known',
            if (s['cover'] != null) '${s['cover']}% of A1',
            learner.minutesInMonth(k) == 1 ? '1 minute read' : '${learner.minutesInMonth(k)} minutes read',
            if (r > 0) r == 1 ? '1 flashcard' : '${grouped(r)} flashcards',
          ];
          final y = int.tryParse(k.substring(0, 4)) ?? 0, mo = int.tryParse(k.substring(5)) ?? 1;
          return (key: k, title: '${_monthNames[(mo - 1).clamp(0, 11)]} $y', line: parts.join(' · '));
        }(),
    ];
  }

  static const _dayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  static const _dayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  static const _deckNames = {
    FlashDeck.a1: 'A1',
    FlashDeck.story: 'Story words',
  };

  static String _plural(int n, String one, [String? many]) => n == 1 ? '1 $one' : '${grouped(n)} ${many ?? '${one}s'}';

  static String _days(Set<int> days) => [for (var i = 0; i < 7; i++) if (days.contains(i)) _dayNames[i]].join(', ');

  @override
  Widget build(BuildContext context) {
    final learner = context.watch<LearnerStore>();
    final cards = context.watch<FlashcardStore?>();
    final c = context.dc;
    final t = Theme.of(context).textTheme;
    final muted = t.bodySmall?.copyWith(color: c.inkMuted);
    final now = LearnerStore.now();
    final week = learner.storiesThisWeek;
    final goal = learner.weeklyGoal;
    final days = learner.daysReadThisWeek;
    final today = now.weekday - 1;
    final met = week >= goal;
    final log = cards?.log ?? const <Map<String, dynamic>>[];
    final allCards = cards?.cards ?? const <FlashCard>[];
    final cardWeek = flashcardWeek(log, LearnerStore.mondayOf(now));
    // Known comes from flashcards, not the reading model.
    final known = cards?.knownWords ?? const <String>{};
    final deck = _deck;
    final cover = deck == null ? null : FlashcardStore.coveragePercent(known, deck);
    if (cover != null && deck!.isNotEmpty) learner.recordMonth(now, known: known.length, cover: cover);

    final weekLine = [
      _plural(learner.minutesThisWeek, 'minute reading', 'minutes reading'),
      cardWeek.reviews == 0
          ? '0 flashcards'
          : '${_plural(cardWeek.reviews, 'flashcard')}, ${_plural(cardWeek.minutes, 'minute')}',
    ].join(' · ');

    final readSpoken = days.isEmpty ? 'No stories finished yet this week' : 'Stories read on ${_days(days)}';
    final cardsSpoken = cardWeek.days.isEmpty ? 'no flashcards yet' : 'flashcards on ${_days(cardWeek.days)}';

    return Scaffold(
      appBar: AppBar(title: const Text('Progress')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Sizes.maxContent),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Space.x5, Space.x4, Space.x5, Space.x6),
            children: [
              GuideAvatar(
                size: AvatarSize.medium,
                pose: met ? GuidePose.delighted : GuidePose.reading,
                line: met ? 'Sehr gut! This week’s stories are read.' : 'Read when it suits you.',
              ),
              const SizedBox(height: Space.x5),
              _Panel(children: [
                Text('This week', style: t.titleMedium),
                const SizedBox(height: Space.x1),
                Text('$week of $goal stories', key: const Key('week-count'), style: t.headlineSmall),
                const SizedBox(height: Space.x2),
                // One square per story in the goal, gold leaf as they're read. Never a warning.
                ExcludeSemantics(
                  child: Wrap(spacing: Space.x2, runSpacing: Space.x2, children: [
                    for (var i = 0; i < goal; i++)
                      Container(
                        width: Sizes.goalDot,
                        height: Sizes.goalDot,
                        decoration: BoxDecoration(
                          color: i < week ? null : c.control,
                          gradient: i < week ? Gild.gradient : null,
                        ),
                      ),
                  ]),
                ),
                const SizedBox(height: Space.x2),
                Text(weekLine, key: const Key('week-minutes'), style: t.bodyMedium?.copyWith(color: c.inkMuted)),
                const SizedBox(height: Space.x3),
                // Days with a finished story are filled; days with flashcards get a small jade square.
                // Empty days are simply empty: no crosses, no red.
                Semantics(
                  label: '$readSpoken; $cardsSpoken.',
                  container: true,
                  excludeSemantics: true,
                  child: Row(children: [
                    for (var i = 0; i < 7; i++) ...[
                      if (i > 0) const SizedBox(width: Space.x1_5),
                      Expanded(
                        child: Column(children: [
                          AspectRatio(
                            aspectRatio: 1,
                            child: Container(
                              key: ValueKey('day-$i-${days.contains(i) ? 'read' : 'empty'}'),
                              decoration: BoxDecoration(
                                color: days.contains(i)
                                    ? Color.alphaBlend(c.accent.withValues(alpha: Tint.dayRead), c.control)
                                    : c.control,
                                border: i == today ? Border.all(color: c.ink, width: Sizes.optionEdge) : null,
                              ),
                              alignment: Alignment.bottomCenter,
                              padding: const EdgeInsets.only(bottom: Space.x1),
                              child: cardWeek.days.contains(i)
                                  ? Container(
                                      key: ValueKey('day-$i-cards'),
                                      width: Space.x1_5,
                                      height: Space.x1_5,
                                      color: c.success,
                                    )
                                  : null,
                            ),
                          ),
                          const SizedBox(height: Space.x1),
                          Text(_dayLetters[i], style: t.labelMedium?.copyWith(color: c.inkMuted)),
                        ]),
                      ),
                    ],
                  ]),
                ),
                const SizedBox(height: Space.x2),
                _Key(items: [
                  (Color.alphaBlend(c.accent.withValues(alpha: Tint.dayRead), c.control), 'Story read'),
                  (c.success, 'Flashcards'),
                ]),
                const SizedBox(height: Space.x2),
                Row(children: [
                  Expanded(child: Text('Weekly goal', style: t.bodyLarge)),
                  IconButton(
                    key: const Key('goal-down'),
                    tooltip: 'Fewer stories',
                    onPressed: goal > 1 ? () => learner.setWeeklyGoal(goal - 1) : null,
                    icon: const Icon(Icons.remove),
                  ),
                  Semantics(
                    label: 'Weekly goal: $goal ${goal == 1 ? 'story' : 'stories'}',
                    excludeSemantics: true,
                    child: SizedBox(
                      width: Space.x8,
                      child: Text('$goal', key: const Key('goal'), textAlign: TextAlign.center, style: t.titleLarge),
                    ),
                  ),
                  IconButton(
                    key: const Key('goal-up'),
                    tooltip: 'More stories',
                    onPressed: goal < 7 ? () => learner.setWeeklyGoal(goal + 1) : null,
                    icon: const Icon(Icons.add),
                  ),
                ]),
                Text('Stories a week. Your pace; it’s only a guide.', style: muted),
              ]),
              if (cards != null) _flashcards(context, cards, learner, now),
              _stories(context, learner, allCards),
              _Panel(children: [
                Text('Words', style: t.titleMedium),
                const SizedBox(height: Space.x2),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _Stat(label: 'words known', value: '${known.length}', valueKey: 'stat-words'),
                  _Stat(
                    label: 'A1 coverage',
                    value: cover == null ? '…' : '$cover%',
                    valueKey: 'stat-coverage',
                    spoken: cover == null ? 'still counting' : null,
                  ),
                ]),
                const SizedBox(height: Space.x2),
                Text('A word is known once its flashcard holds for three weeks, or you tap Know it.', style: muted),
              ]),
              _Panel(children: [
                Text('Over the months', style: t.titleMedium),
                const SizedBox(height: Space.x2),
                for (final m in _months(learner, known.length, cover, reviewsByMonth(log)))
                  Padding(
                    padding: const EdgeInsets.only(bottom: Space.x2),
                    child: Column(key: Key('month-${m.key}'), crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(m.title, style: t.titleSmall),
                      Text(m.line, style: muted),
                    ]),
                  ),
                Text('Counting started in December 2026.', style: muted),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _flashcards(BuildContext context, FlashcardStore cards, LearnerStore learner, DateTime now) {
    final c = context.dc;
    final t = Theme.of(context).textTheme;
    final muted = t.bodySmall?.copyWith(color: c.inkMuted);
    final due = dueCounts(cards.cards, now, decks: learner.flashDecks);
    final remembered = rememberedPercent(cards.log, now);
    final deck = _deck;
    final progress = deck == null ? null : deckProgress(cards.cards, deck);
    final toSort =
        deck == null ? 0 : cards.sortCandidates(deck: deck, known: learner.knownWords, decks: learner.flashDecks).length;
    final sorted = cards.sortedCount;
    return _Panel(key: const Key('panel-flashcards'), children: [
      Text('Flashcards', style: t.titleMedium),
      const SizedBox(height: Space.x2),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _Stat(label: 'due today', value: grouped(due.today), valueKey: 'stat-due-today'),
        _Stat(label: 'due tomorrow', value: grouped(due.tomorrow), valueKey: 'stat-due-tomorrow'),
        _Stat(
          label: 'remembered',
          value: remembered == null ? '…' : '$remembered%',
          valueKey: 'stat-remembered',
          spoken: remembered == null ? 'not enough reviews yet' : null,
        ),
      ]),
      const SizedBox(height: Space.x3),
      Divider(height: 1, thickness: 1, color: c.divider),
      const SizedBox(height: Space.x2),
      for (final d in const [FlashDeck.a1, FlashDeck.story])
        _DeckBar(name: _deckNames[d]!, deck: d, progress: progress?[d]),
      const SizedBox(height: Space.x1),
      _Key(items: [
        (c.accent, 'Known'),
        (_learningColour(c), 'Learning'),
        (c.control, 'Not started'),
      ]),
      if (toSort > 0) ...[
        const SizedBox(height: Space.x2),
        Text('Quick sort: ${grouped(sorted)} of ${grouped(sorted + toSort)} sorted',
            key: const Key('quick-sort'), style: muted),
      ],
    ]);
  }

  Widget _stories(BuildContext context, LearnerStore learner, List<FlashCard> cards) {
    final c = context.dc;
    final t = Theme.of(context).textTheme;
    final muted = t.bodySmall?.copyWith(color: c.inkMuted);
    final readLog = learner.readLog;
    final quiz = averageQuiz(learner.quizScores, learner.quizTotals);
    final seconds = learner.readingSeconds.values.fold(0, (a, b) => a + b);
    final levels = _levels;
    final byLevel = levels == null ? null : storiesByLevel(readLog, levels);
    final lookedUp = wordsLookedUp(cards, learner.learningWords);
    final most = byLevel == null || byLevel.isEmpty ? 0 : byLevel.values.reduce((a, b) => a > b ? a : b);
    final levelRows = byLevel == null
        ? const <int>[]
        : ({1, 2, ...byLevel.keys}.toList()..sort());
    return _Panel(key: const Key('panel-stories'), children: [
      Text('Stories', style: t.titleMedium),
      const SizedBox(height: Space.x2),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _Stat(label: 'stories finished', value: grouped(readLog.length), valueKey: 'stat-stories'),
        _Stat(label: 'words read', value: grouped(learner.wordsRead), valueKey: 'stat-words-read'),
      ]),
      const SizedBox(height: Space.x3),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _Stat(
          label: 'average quiz score',
          value: quiz == null ? 'None yet' : '${quiz.mean.toStringAsFixed(1)} of ${quiz.outOf}',
          valueKey: 'stat-quiz',
          spoken: quiz == null ? 'no quizzes yet' : null,
        ),
        _Stat(
          label: 'reading time',
          value: shortDuration(seconds),
          valueKey: 'stat-time',
          spoken: spokenDuration(seconds),
        ),
      ]),
      if (byLevel != null && readLog.isNotEmpty) ...[
        const SizedBox(height: Space.x3),
        Text('By level', style: muted),
        const SizedBox(height: Space.x1),
        for (final l in levelRows)
          Semantics(
            label: '${cefrLabel(l)}: ${_plural(byLevel[l] ?? 0, 'story', 'stories')}',
            container: true,
            excludeSemantics: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.x1),
              child: Row(children: [
                SizedBox(width: Space.x8 + Space.x6, child: Text(cefrLabel(l), style: t.bodySmall)),
                Expanded(
                  child: _Bar(
                    height: Space.x2,
                    total: most,
                    parts: [(byLevel[l] ?? 0, c.accent)],
                  ),
                ),
                SizedBox(
                  width: Space.x8 + Space.x2,
                  child: Text('${byLevel[l] ?? 0}',
                      key: Key('level-$l'), textAlign: TextAlign.end, style: t.bodySmall),
                ),
              ]),
            ),
          ),
      ],
      const SizedBox(height: Space.x3),
      Text('Words looked up: ${_plural(lookedUp, 'different word')}', key: const Key('looked-up'), style: muted),
    ]);
  }
}

/// Learning cards on the deck bars: a darker gold, between known and not started.
Color _learningColour(DongpoColors c) => Color.alphaBlend(c.accent.withValues(alpha: .5), c.control);

/// A quiet surface panel on the progress page.
class _Panel extends StatelessWidget {
  const _Panel({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.dc;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: Space.x2),
      padding: const EdgeInsets.all(Space.x3_5),
      color: c.surface,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
    );
  }
}

/// A figure and its label. [spoken] replaces the figure for TalkBack where the text alone would
/// read badly ("5h 40m", "…").
class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.valueKey, this.spoken});
  final String label, value, valueKey;
  final String? spoken;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Expanded(
      child: MergeSemantics(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, key: Key(valueKey), semanticsLabel: spoken, style: t.headlineSmall),
          Text(label, style: t.bodySmall?.copyWith(color: context.dc.inkMuted)),
        ]),
      ),
    );
  }
}

/// A flat bar in parts, each a share of [total]; the rest is the control colour.
class _Bar extends StatelessWidget {
  const _Bar({required this.height, required this.total, required this.parts});
  final double height;
  final int total;
  final List<(int, Color)> parts;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: height,
      color: context.dc.control,
      child: LayoutBuilder(builder: (context, box) {
        return Row(children: [
          for (final (n, colour) in parts)
            if (total > 0 && n > 0) Container(width: box.maxWidth * n / total, color: colour),
        ]);
      }),
    );
  }
}

/// One deck's bar: known in gold, learning in darker gold, the rest not started.
class _DeckBar extends StatelessWidget {
  const _DeckBar({required this.name, required this.deck, required this.progress});
  final String name;
  final FlashDeck deck;
  final DeckProgress? progress;

  @override
  Widget build(BuildContext context) {
    final c = context.dc;
    final t = Theme.of(context).textTheme;
    final p = progress;
    final String detail, spoken;
    if (p == null) {
      detail = '…';
      spoken = '$name: still counting';
    } else if (p.total == 0) {
      detail = deck == FlashDeck.story ? 'Tap a word in a story to add it' : 'No words';
      spoken = '$name: $detail';
    } else {
      detail = '${grouped(p.known)} known · ${grouped(p.learning)} learning · ${grouped(p.total)}';
      spoken = '$name: ${grouped(p.known)} known, ${grouped(p.learning)} learning, '
          '${grouped(p.total - p.known - p.learning)} not started, of ${grouped(p.total)} words';
    }
    return Semantics(
      label: spoken,
      container: true,
      excludeSemantics: true,
      child: Padding(
        key: Key('deck-${deck.name}'),
        padding: const EdgeInsets.symmetric(vertical: Space.x1_5),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Flexible(child: Text(name, style: t.bodyMedium)),
            const SizedBox(width: Space.x2),
            Expanded(
              child: Text(detail,
                  key: Key('deck-${deck.name}-detail'),
                  textAlign: TextAlign.end,
                  style: t.bodySmall?.copyWith(color: c.inkMuted)),
            ),
          ]),
          const SizedBox(height: Space.x1),
          _Bar(
            height: Space.x2_5,
            total: p?.total ?? 0,
            parts: [(p?.known ?? 0, c.accent), (p?.learning ?? 0, _learningColour(c))],
          ),
        ]),
      ),
    );
  }
}

/// A small colour key. Decorative for TalkBack: each figure says what it is.
class _Key extends StatelessWidget {
  const _Key({required this.items});
  final List<(Color, String)> items;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.dc;
    return ExcludeSemantics(
      child: Wrap(spacing: Space.x3_5, runSpacing: Space.x1, children: [
        for (final (colour, label) in items)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: Space.x2_5, height: Space.x2_5, color: colour),
            const SizedBox(width: Space.x1_5),
            Flexible(child: Text(label, style: t.labelMedium?.copyWith(color: c.inkMuted))),
          ]),
      ]),
    );
  }
}
