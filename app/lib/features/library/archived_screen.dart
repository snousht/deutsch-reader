import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/data/learner_store.dart';
import '../../core/models/story.dart';
import '../../core/theme/theme.dart';
import 'library_screen.dart' show StoryCard, StoryStatus;

/// What the ⋮ menu on a story card can do.
enum StoryMenuChoice { archive, unarchive, delete }

/// Stories the learner archived. Each can be opened, or put back in the library list.
class ArchivedScreen extends StatefulWidget {
  const ArchivedScreen({
    super.key,
    required this.stories,
    required this.onOpen,
    required this.onDelete,
  });

  /// Every story the library knows; the screen shows the archived ones.
  final List<StorySummary> stories;

  final Future<void> Function(String id) onOpen;

  /// Asks, then deletes the story (the library's Delete). True when it was deleted.
  final Future<bool> Function(StorySummary s) onDelete;

  @override
  State<ArchivedScreen> createState() => _ArchivedScreenState();
}

class _ArchivedScreenState extends State<ArchivedScreen> {
  final _deleted = <String>{};

  Future<void> _unarchive(StorySummary s) async {
    final learner = context.read<LearnerStore>();
    await learner.setArchived(s.id, false);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      content: Text('“${s.titleEn}” is back in the library.'),
      // A message with Undo would otherwise stay until tapped; let it go after the usual few seconds.
      persist: false,
      action: SnackBarAction(label: 'Undo', onPressed: () => learner.setArchived(s.id, true)),
    ));
  }

  Future<void> _menu(StorySummary s, StoryMenuChoice choice) async {
    if (choice == StoryMenuChoice.unarchive) return _unarchive(s);
    if (choice == StoryMenuChoice.delete && await widget.onDelete(s) && mounted) {
      setState(() => _deleted.add(s.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final learner = context.watch<LearnerStore>();
    final archived = learner.archivedIds;
    final finished = learner.finishedIds;
    final c = context.dc;
    final list = [for (final s in widget.stories) if (archived.contains(s.id) && !_deleted.contains(s.id)) s];
    return Scaffold(
      appBar: AppBar(title: const Text('Archived')),
      body: list.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(Space.x6),
                child: Text('Nothing archived. Use ⋮ on a story in the library to archive it.',
                    key: const Key('archived-empty'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: c.inkMuted)),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(Space.x4, Space.x3, Space.x4, Space.x6),
              children: [
                for (final s in list) ...[
                  StoryCard(
                    key: ValueKey('archived-${s.id}'),
                    s: s,
                    status: StoryStatus(
                      read: finished.contains(s.id),
                      quizCorrect: learner.quizScores[s.id],
                      quizTotal: learner.quizTotals[s.id],
                    ),
                    onTap: () => widget.onOpen(s.id),
                    archived: true,
                    onMenu: (choice) => _menu(s, choice),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      key: ValueKey('unarchive-${s.id}'),
                      onPressed: () => _unarchive(s),
                      icon: const Icon(Icons.unarchive_outlined, size: Sizes.iconMd),
                      label: Text('Unarchive', semanticsLabel: 'Unarchive ${s.titleEn}'),
                    ),
                  ),
                  const SizedBox(height: Space.x1),
                ],
              ],
            ),
    );
  }
}
