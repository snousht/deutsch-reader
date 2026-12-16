import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/data/flashcard_store.dart';
import '../../core/data/a1_deck.dart';
import '../../core/data/learner_store.dart';
import '../../core/theme/theme.dart';
import '../common/gild.dart';
import '../common/cefr_stamp.dart';
import '../guide/guide_avatar.dart';
import 'flashcard_session_screen.dart';

/// Rough time per card, for "about 9 minutes".
const _secondsPerReview = 8, _secondsPerNew = 20;

/// From this many waiting reviews, Today becomes a welcome-back panel (docs/VISUAL-DIRECTION.md §6).
const backlogFrom = 50;

/// The CEFR stamp on a deck row, smaller than its default.
const double _stamp = 30;

int minutesFor(int reviews, int fresh) {
  final s = reviews * _secondsPerReview + fresh * _secondsPerNew;
  return s == 0 ? 0 : (s / 60).ceil();
}

/// Flashcard home (docs/FLASHCARDS.md §3.5): today's cards, a calm backlog panel after missed
/// days, and the decks.
class FlashcardsHomeScreen extends StatefulWidget {
  const FlashcardsHomeScreen({super.key, this.loadDeck, this.clock});

  /// Loads the A1 deck; tests pass a small one.
  final Future<List<FlashCard>> Function()? loadDeck;
  final DateTime Function()? clock;

  @override
  State<FlashcardsHomeScreen> createState() => _FlashcardsHomeScreenState();
}

class _FlashcardsHomeScreenState extends State<FlashcardsHomeScreen> {
  List<FlashCard> _deck = const [];
  bool _loaded = false;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final deck = await (widget.loadDeck ?? A1Deck.load)();
    if (mounted) {
      setState(() {
        _deck = deck;
        _loaded = true;
      });
    }
  }

  void _start(List<FlashCard> queue) {
    Navigator.push(context,
        MaterialPageRoute(builder: (_) => FlashcardSessionScreen(cards: queue, clock: widget.clock, keepGoing: _keepGoing)));
  }

  /// How many new cards a burst adds.
  static const burst = 10;

  List<FlashCard> _fresh() {
    final store = context.read<FlashcardStore>();
    final learner = context.read<LearnerStore>();
    return store.newCards(_now(),
        perDay: learner.newCardsPerDay, deck: _deck, known: learner.knownWords, decks: learner.flashDecks);
  }

  List<FlashCard> _moreNew() {
    final learner = context.read<LearnerStore>();
    return context
        .read<FlashcardStore>()
        .extraNewCards(count: burst, deck: _deck, known: learner.knownWords, decks: learner.flashDecks);
  }

  List<FlashCard> _ahead() =>
      context.read<FlashcardStore>().aheadCards(_now(), decks: context.read<LearnerStore>().flashDecks);

  late final _keepGoing = KeepGoing(
    todayLeft: () =>
        context.read<FlashcardStore>().dueCards(_now(), decks: context.read<LearnerStore>().flashDecks).length +
        _fresh().length,
    moreNew: _moreNew,
    ahead: _ahead,
  );

  @override
  Widget build(BuildContext context) {
    final store = context.watch<FlashcardStore>();
    final learner = context.watch<LearnerStore>();
    final t = Theme.of(context).textTheme;
    final c = context.dc;
    final now = _now();
    final decks = learner.flashDecks;
    final due = store.dueCards(now, decks: decks);
    final fresh = _loaded ? _fresh() : const <FlashCard>[];
    final backlog = due.length >= backlogFrom;
    final toSort =
        _loaded ? store.sortCandidates(deck: _deck, known: learner.knownWords, decks: decks) : const <FlashCard>[];

    return Scaffold(
      appBar: AppBar(title: const Text('Flashcards')),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: Sizes.maxContent),
                child: ListView(padding: const EdgeInsets.all(Space.x4), children: [
                  if (toSort.isNotEmpty) ...[
                    _quickSort(context, store, toSort),
                    const SizedBox(height: Space.x4),
                  ],
                  backlog ? _welcomeBack(context, due) : _today(context, due, fresh),
                  const SizedBox(height: Space.x6),
                  const SectionHeading('Decks'),
                  const SizedBox(height: Space.x2),
                  for (final d in allFlashDecks) _deckRow(context, store, learner, d),
                  const SizedBox(height: Space.x4),
                  Text('New cards a day: ${learner.newCardsPerDay}. Change it in Settings.',
                      style: t.bodySmall?.copyWith(color: c.inkMuted)),
                ]),
              ),
            ),
    );
  }

  Widget _today(BuildContext context, List<FlashCard> due, List<FlashCard> fresh) {
    final t = Theme.of(context).textTheme;
    final c = context.dc;
    final none = due.isEmpty && fresh.isEmpty;
    Widget figure(String key, int n, String label) => Expanded(
          child: Semantics(
            label: '$n $label',
            excludeSemantics: true,
            child: Column(children: [
              Text('$n', key: Key(key), style: _figure(context)),
              Text(label, style: t.bodySmall?.copyWith(color: c.inkMuted)),
            ]),
          ),
        );
    return GildedPanel(
      key: const Key('today'),
      topEdge: true,
      padding: const EdgeInsets.all(Space.x4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Today', style: t.titleMedium),
        const SizedBox(height: Space.x3),
        Row(children: [
          figure('today-new', fresh.length, 'new'),
          figure('today-due', due.length, 'reviews'),
          figure('today-minutes', minutesFor(due.length, fresh.length), 'minutes'),
        ]),
        const SizedBox(height: Space.x4),
        if (none)
          KeepGoingPanel(
            more: _moreNew(),
            ahead: _ahead(),
            onStart: _start,
            none: Text('All done for today. New cards come tomorrow.',
                key: const Key('all-done'), textAlign: TextAlign.center, style: t.bodyMedium),
          )
        else
          FilledButton(
            key: const Key('start'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(Sizes.buttonTall)),
            onPressed: () => _start([...due, ...fresh]),
            child: const Text('Start'),
          ),
      ]),
    );
  }

  /// The quick sort's way in, while A1 words are left.
  Widget _quickSort(BuildContext context, FlashcardStore store, List<FlashCard> words) {
    final t = Theme.of(context).textTheme;
    final c = context.dc;
    final n = words.length;
    final started = store.sortedCount > 0;
    return GildedPanel(
      key: const Key('quick-sort'),
      topEdge: true,
      padding: const EdgeInsets.all(Space.x4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Quick sort', style: t.titleMedium),
        const SizedBox(height: Space.x1),
        Text(
            n == 1
                ? '1 word you may know already. Tap Know it or Not sure; it doesn’t use today’s new cards.'
                : '$n words you may know already. Tap Know it or Not sure; it doesn’t use today’s new cards.',
            key: const Key('quick-sort-left'),
            style: t.bodyMedium?.copyWith(color: c.inkMuted)),
        const SizedBox(height: Space.x3),
        OutlinedButton(
          key: const Key('start-sort'),
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(Sizes.buttonTall)),
          onPressed: () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => QuickSortScreen(cards: words, clock: widget.clock))),
          child: Text(started ? 'Carry on sorting' : 'Start the quick sort'),
        ),
      ]),
    );
  }

  Widget _welcomeBack(BuildContext context, List<FlashCard> due) {
    final t = Theme.of(context).textTheme;
    final c = context.dc;
    final n = due.length;
    final tenMinutes = (10 * 60 / _secondsPerReview).floor();
    return GildedPanel(
      key: const Key('welcome-back'),
      topEdge: true,
      padding: const EdgeInsets.all(Space.x4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const GuideAvatar(
            size: AvatarSize.inline, pose: GuidePose.bow, line: 'Welcome back. The cards kept your place.'),
        const SizedBox(height: Space.x4),
        Text('$n reviews are waiting', style: t.titleMedium),
        const SizedBox(height: Space.x1),
        Text(
            'About ${minutesFor(n, 0)} minutes in all. Do as much as suits you; new cards wait until reviews are done.',
            style: t.bodyMedium?.copyWith(color: c.inkMuted)),
        const SizedBox(height: Space.x4),
        FilledButton(
          key: const Key('do-ten-minutes'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(Sizes.buttonTall)),
          onPressed: () => _start(due.take(tenMinutes).toList()),
          child: const Text('Do 10 minutes'),
        ),
        const SizedBox(height: Space.x2),
        OutlinedButton(
          key: const Key('do-all'),
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(Sizes.buttonTall)),
          onPressed: () => _start(due),
          child: Text('Do all $n'),
        ),
      ]),
    );
  }

  TextStyle _figure(BuildContext context) => TextStyle(
      fontFamily: BrandFonts.display,
      fontSize: 28,
      fontWeight: FontWeight.w300,
      color: context.dc.ink,
      height: 1.2);

  Widget _deckRow(BuildContext context, FlashcardStore store, LearnerStore learner, FlashDeck d) {
    final t = Theme.of(context).textTheme;
    final c = context.dc;
    // The A1 deck counts by word, so a word started as a story word still counts in A1.
    final words = d == FlashDeck.story ? null : {for (final x in _deck) if (x.deck == d) x.word};
    final mine = [
      for (final x in store.cards)
        if (words == null ? x.deck == d : words.contains(x.word)) x
    ];
    final learned = mine.where((x) => !x.isNew || x.known).length;
    final total = words?.length ?? mine.length;
    final on = learner.flashDecks.contains(d);
    final (name, about) = switch (d) {
      FlashDeck.story => ('Story words', 'Words you tapped while reading'),
      FlashDeck.a1 => ('A1', 'The A1 word list'),
    };
    return GildedSwitchTile(
      key: Key('deck-${d.name}'),
      value: on,
      onChanged: (v) => learner.setFlashDeck(d, v),
      title: Row(children: [
        if (d != FlashDeck.story) ...[
          const ExcludeSemantics(child: CefrStamp(level: 'A1', size: _stamp)),
          const SizedBox(width: Space.x3),
        ],
        Flexible(child: Text(name, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w600))),
        if (d == FlashDeck.story) ...[
          const SizedBox(width: Space.x2),
          Text('First', style: t.labelMedium?.copyWith(color: c.accent)),
        ],
      ]),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(total == 0 ? about : '$learned of $total started', style: t.bodySmall?.copyWith(color: c.inkMuted)),
        const SizedBox(height: Space.x1),
        GildedProgress(value: total == 0 ? 0 : learned / total, semanticsLabel: '$name progress'),
      ]),
    );
  }
}
