import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/data/flashcard_store.dart';
import '../../core/data/a1_deck.dart';
import '../../core/data/learner_store.dart';
import '../../core/theme/theme.dart';
import '../common/gild.dart';
import '../guide/guide_avatar.dart';

/// The library's "Your week" card: on a Monday, words known,
/// A1 coverage and last week's reading time, until closed. No streaks, no notification.
///
/// It also saves this month's figures each time they change, so "Over the months" has them even
/// in a month Progress is never opened.
class YourWeekCard extends StatefulWidget {
  const YourWeekCard({super.key, this.loadDeck});

  /// Loads the A1 deck for coverage; tests pass a small one.
  final Future<List<FlashCard>> Function()? loadDeck;

  @override
  State<YourWeekCard> createState() => _YourWeekCardState();
}

class _YourWeekCardState extends State<YourWeekCard> {
  List<FlashCard>? _deck;

  @override
  void initState() {
    super.initState();
    if (context.read<FlashcardStore?>() == null) return;
    (widget.loadDeck ?? A1Deck.load)().then((d) {
      if (mounted) setState(() => _deck = d);
    });
  }

  @override
  Widget build(BuildContext context) {
    final learner = context.watch<LearnerStore>();
    final cards = context.watch<FlashcardStore?>();
    final deck = _deck;
    if (cards == null || deck == null || deck.isEmpty) return const SizedBox.shrink();
    final known = cards.knownWords;
    final cover = FlashcardStore.coveragePercent(known, deck);
    final now = LearnerStore.now();
    learner.recordMonth(now, known: known.length, cover: cover);
    if (!learner.showWeekCard) return const SizedBox.shrink();
    final t = Theme.of(context).textTheme;
    final c = context.dc;
    final monday = LearnerStore.mondayOf(now);
    final minutes = learner.minutesInWeek(DateTime(monday.year, monday.month, monday.day - 7));
    return Padding(
      padding: const EdgeInsets.only(top: Space.x2),
      child: GildedPanel(
        key: const Key('your-week'),
        topEdge: true,
        padding: const EdgeInsets.all(Space.x4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text('Your week', style: t.titleMedium)),
            IconButton(
              key: const Key('close-week'),
              tooltip: 'Close',
              icon: const Icon(Icons.close),
              onPressed: () => learner.closeWeekCard(monday),
            ),
          ]),
          const GuideAvatar(size: AvatarSize.inline, pose: GuidePose.delighted, line: 'A new week of reading.', panel: false),
          const SizedBox(height: Space.x3),
          Text(minutes == 1 ? '1 minute read last week' : '$minutes minutes read last week',
              key: const Key('week-card-minutes'), style: t.bodyLarge),
          const SizedBox(height: Space.x1),
          Text('${known.length == 1 ? '1 word' : '${known.length} words'} known · $cover% of A1',
              key: const Key('week-card-known'), style: t.bodyMedium?.copyWith(color: c.inkMuted)),
        ]),
      ),
    );
  }
}
