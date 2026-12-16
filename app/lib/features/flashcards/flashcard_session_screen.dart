import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/data/flashcard_store.dart';
import '../../core/data/learner_store.dart';
import '../../core/theme/theme.dart';
import '../../services/audio_service.dart';
import '../../services/tts_audio_service.dart';
import '../common/gild.dart';
import '../guide/guide_avatar.dart';
import '../home/home_shell.dart';

/// The controls under the card at their tallest: "Know it", a gap and the rating buttons.
const _controlsHeight = Sizes.touchTarget + Space.x2 + 60;

/// A card rated Again comes back later in the same session, at most this many times.
const _maxRepeats = 2;

/// "10 min", "5 h", "3 days", "2 months", "1 year": a rating button's next interval.
String intervalLabel(Duration d) {
  if (d.inMinutes < 60) return '${d.inMinutes < 1 ? 1 : d.inMinutes} min';
  if (d.inHours < 24) return '${d.inHours} h';
  final days = (d.inHours / 24).round();
  if (days < 31) return days == 1 ? '1 day' : '$days days';
  if (days < 365) {
    final m = (days / 30).round();
    return m == 1 ? '1 month' : '$m months';
  }
  final y = (days / 365).round();
  return y == 1 ? '1 year' : '$y years';
}

/// What can follow today's cards, for a burst beyond the day's allowance (docs/FLASHCARDS.md §2).
/// Each is worked out when asked, so it reflects the answers just given.
class KeepGoing {
  const KeepGoing({required this.todayLeft, required this.moreNew, required this.ahead});

  /// Cards still waiting today: due reviews and the day's new cards.
  final int Function() todayLeft;

  /// The next new cards beyond the day's allowance, and the started cards due soonest.
  final List<FlashCard> Function() moreNew, ahead;
}

/// "Done for today. Keep going?" with "10 more new cards" and "Practise ahead". A button shows
/// only when it has cards; with neither, [none] is shown instead.
class KeepGoingPanel extends StatelessWidget {
  const KeepGoingPanel({super.key, required this.more, required this.ahead, required this.onStart, this.none});

  final List<FlashCard> more, ahead;
  final void Function(List<FlashCard> cards) onStart;
  final Widget? none;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    if (more.isEmpty && ahead.isEmpty) return none ?? const SizedBox.shrink();
    final n = more.length;
    return Column(key: const Key('keep-going'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Done for today. Keep going?',
          key: const Key('all-done'), textAlign: TextAlign.center, style: t.bodyMedium),
      if (more.isNotEmpty) ...[
        const SizedBox(height: Space.x3),
        OutlinedButton(
          key: const Key('more-new'),
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(Sizes.buttonTall)),
          onPressed: () => onStart(more),
          child: Text(n == 1 ? '1 more new card' : '$n more new cards'),
        ),
      ],
      if (ahead.isNotEmpty) ...[
        const SizedBox(height: Space.x2),
        OutlinedButton(
          key: const Key('practise-ahead'),
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(Sizes.buttonTall)),
          onPressed: () => onStart(ahead),
          child: Semantics(
            label: 'Practise ahead, ${ahead.length} ${ahead.length == 1 ? 'card' : 'cards'} due soon',
            excludeSemantics: true,
            child: const Text('Practise ahead'),
          ),
        ),
      ],
    ]);
  }
}

/// A flashcard session (docs/FLASHCARDS.md §3.5, docs/VISUAL-DIRECTION.md §6): the front, a tap to
/// show the back, Again / Good / Easy, "Know it" on a first showing, then the end of session.
class FlashcardSessionScreen extends StatefulWidget {
  const FlashcardSessionScreen({super.key, required this.cards, this.clock, this.audio, this.keepGoing});

  final List<FlashCard> cards;
  final DateTime Function()? clock;

  /// Offers more cards on the end screen once today's are done. None when null.
  final KeepGoing? keepGoing;

  /// Speech for the play buttons; on-device TTS when null.
  final AudioService? audio;

  @override
  State<FlashcardSessionScreen> createState() => _FlashcardSessionScreenState();
}

class _FlashcardSessionScreenState extends State<FlashcardSessionScreen> {
  late final List<FlashCard> _queue = [...widget.cards];
  final _repeats = <String, int>{};
  final _newWords = <String>{};
  final _reviewed = <String>{};
  final _missed = <String>{};
  int _i = 0;
  bool _shown = false;
  bool _busy = false;
  late final DateTime _started = _now();
  late DateTime _cardAt = _started;
  AudioService? _audio;

  DateTime _now() => (widget.clock ?? DateTime.now)();
  bool get _done => _i >= _queue.length;

  @override
  void dispose() {
    final a = _audio;
    if (a != null) {
      a.stop();
      if (widget.audio == null) a.dispose();
    }
    super.dispose();
  }

  Future<void> _say(String text) async {
    final a = _audio ??= widget.audio ?? TtsAudioService();
    final speed = context.read<LearnerStore>().ttsSpeed;
    await a.stop();
    if (await a.init()) await a.speak(text, speed: speed);
  }

  void _next() => setState(() {
        _i++;
        _shown = false;
        _cardAt = _now();
      });

  Future<void> _rate(FlashRating r) async {
    if (_busy || _done) return;
    _busy = true;
    try {
      final card = _queue[_i];
      final wasNew = card.isNew;
      final now = _now();
      final kept = await context.read<FlashcardStore>().review(card, r, now: now, took: now.difference(_cardAt));
      if (wasNew) {
        _newWords.add(card.word);
      } else if (!_newWords.contains(card.word)) {
        _reviewed.add(card.word);
      }
      if (r == FlashRating.again) {
        _missed.add(card.word);
        final n = _repeats[card.word] = (_repeats[card.word] ?? 0) + 1;
        if (n <= _maxRepeats) _queue.add(kept);
      }
      if (mounted) _next();
    } finally {
      _busy = false;
    }
  }

  Future<void> _knowIt() async {
    if (_busy || _done) return;
    _busy = true;
    try {
      final card = _queue[_i];
      final learner = context.read<LearnerStore>();
      await context.read<FlashcardStore>().knowIt(card, now: _now());
      await learner.markKnown(card.word);
      if (mounted) _next();
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return _end(context);
    final c = context.dc;
    final t = Theme.of(context).textTheme;
    final card = _queue[_i];
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
            key: const Key('close-session'),
            icon: const Icon(Icons.close),
            tooltip: 'Close',
            onPressed: () => Navigator.pop(context)),
        title: Text('${_i + 1} of ${_queue.length}',
            key: const Key('session-count'), style: t.titleSmall?.copyWith(color: c.inkMuted)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(Sizes.progressThin),
          child: GildedProgress(value: _i / _queue.length, height: Sizes.progressThin),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Sizes.maxContent),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // The card fills the space above the buttons, so the word sits mid-screen and a tap
              // anywhere on it shows the answer; everything to press is in thumb reach below.
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) => SingleChildScrollView(
                    padding: const EdgeInsets.all(Space.x4),
                    child: _CardFace(
                      key: ValueKey('card-$_i'),
                      card: card,
                      shown: _shown,
                      minHeight: (box.maxHeight - 2 * Space.x4).clamp(0.0, double.infinity),
                      onShow: () => setState(() => _shown = true),
                      onSay: _say,
                    ),
                  ),
                ),
              ),
              // The same height front and back, so the card never jumps; the controls sit right
              // under the card (the same gap as above it) and any spare height goes below them.
              Padding(
                padding: const EdgeInsets.fromLTRB(Space.x4, 0, Space.x4, Space.x4),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: _controlsHeight),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: _shown ? _ratings(context, card) : _showButton(context),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _showButton(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      FilledButton(
        key: const Key('show-answer'),
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(Sizes.buttonTall)),
        onPressed: () => setState(() => _shown = true),
        child: const Text('Show answer'),
      ),
      const SizedBox(height: Space.x2),
      ExcludeSemantics(child: Text('Or tap anywhere on the card', style: t.bodySmall?.copyWith(color: context.dc.inkMuted))),
    ]);
  }

  Widget _ratings(BuildContext context, FlashCard card) {
    final c = context.dc;
    final t = Theme.of(context).textTheme;
    final next = context.read<FlashcardStore>().intervals(card, now: _now());
    Widget label(String name, FlashRating r, {Color? sub}) => Column(mainAxisSize: MainAxisSize.min, children: [
          Text(name),
          Text(intervalLabel(next[r]!), style: t.labelSmall?.copyWith(color: sub ?? c.inkMuted)),
        ]);
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.lg));
    const size = Size.fromHeight(60);
    const pad = EdgeInsets.symmetric(horizontal: Space.x1, vertical: Space.x2);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (card.isNew) ...[
        TextButton(
          key: const Key('know-it'),
          style: TextButton.styleFrom(minimumSize: const Size(0, Sizes.touchTarget)),
          onPressed: _knowIt,
          child: const Text('Know it: don’t show again', style: TextStyle(decoration: TextDecoration.underline)),
        ),
        const SizedBox(height: Space.x2),
      ],
      Row(children: [
        Expanded(
          child: OutlinedButton(
            key: const Key('rate-again'),
            style: OutlinedButton.styleFrom(minimumSize: size, shape: shape, padding: pad),
            onPressed: () => _rate(FlashRating.again),
            child: label('Again', FlashRating.again),
          ),
        ),
        const SizedBox(width: Space.x2),
        Expanded(
          child: FilledButton(
            key: const Key('rate-good'),
            style: FilledButton.styleFrom(minimumSize: size, shape: shape, padding: pad),
            onPressed: () => _rate(FlashRating.good),
            child: label('Good', FlashRating.good, sub: c.onPrimary),
          ),
        ),
        const SizedBox(width: Space.x2),
        Expanded(
          child: OutlinedButton(
            key: const Key('rate-easy'),
            style: OutlinedButton.styleFrom(minimumSize: size, shape: shape, padding: pad),
            onPressed: () => _rate(FlashRating.easy),
            child: label('Easy', FlashRating.easy),
          ),
        ),
      ]),
    ]);
  }

  /// The keep-going panel, once today's cards are all done.
  Widget? _keepGoing() {
    final k = widget.keepGoing;
    if (k == null || k.todayLeft() > 0) return null;
    final more = k.moreNew(), ahead = k.ahead();
    if (more.isEmpty && ahead.isEmpty) return null;
    return KeepGoingPanel(
      more: more,
      ahead: ahead,
      onStart: (cards) => Navigator.pushReplacement(
          context,
          MaterialPageRoute(
              builder: (_) =>
                  FlashcardSessionScreen(cards: cards, clock: widget.clock, audio: widget.audio, keepGoing: k))),
    );
  }

  Widget _end(BuildContext context) {
    final c = context.dc;
    final t = Theme.of(context).textTheme;
    final store = context.read<FlashcardStore>();
    final n = _newWords.length;
    final line = n == 0
        ? 'Reviews done, and the tea is still warm.'
        : n == 1
            ? 'One new word, and the tea is still warm.'
            : 'You met $n new words, and the tea is still warm.';
    final minutes = (_now().difference(_started).inSeconds / 60).ceil().clamp(1, 999);
    final keep = _keepGoing();
    Widget stat(String key, int v, String label) => Expanded(
          child: Semantics(
            label: '$v $label',
            excludeSemantics: true,
            child: Column(children: [
              Text('$v',
                  key: Key(key),
                  style: TextStyle(
                      fontFamily: BrandFonts.display, fontSize: 28, fontWeight: FontWeight.w300, color: c.ink)),
              Text(label, style: t.bodySmall?.copyWith(color: c.inkMuted)),
            ]),
          ),
        );
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.close), tooltip: 'Close', onPressed: () => Navigator.pop(context)),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Sizes.maxContent),
          child: ListView(key: const Key('session-end'), padding: const EdgeInsets.all(Space.x4), children: [
            GuideAvatar(size: AvatarSize.large, pose: GuidePose.delighted, line: 'Gut gemacht! $line'),
            const SizedBox(height: Space.x4),
            GildedPanel(
              padding: const EdgeInsets.all(Space.x4),
              child: Row(children: [
                stat('end-new', n, n == 1 ? 'new word' : 'new words'),
                stat('end-reviewed', _reviewed.length, 'reviewed'),
                stat('end-minutes', minutes, minutes == 1 ? 'minute' : 'minutes'),
              ]),
            ),
            if (_missed.isNotEmpty) ...[
              const SizedBox(height: Space.x6),
              const SectionHeading('See again soon'),
              const SizedBox(height: Space.x2),
              Wrap(spacing: Space.x4, runSpacing: Space.x2, children: [
                for (final w in _missed)
                  _HeadWord(card: store.card(w), fallback: w, style: context.type.glossWord),
              ]),
            ],
            if (keep != null) ...[
              const SizedBox(height: Space.x6),
              keep,
            ],
            const SizedBox(height: Space.x8),
            FilledButton(
              key: const Key('back-to-reading'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(Sizes.buttonTall)),
              onPressed: () {
                Navigator.popUntil(context, (r) => r.isFirst);
                homeTab.value = HomeTab.stories; // the shell shows Stories
              },
              child: const Text('Back to reading'),
            ),
            const SizedBox(height: Space.x2),
            OutlinedButton(
              key: const Key('session-done'),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(Sizes.buttonTall)),
              onPressed: () => Navigator.pop(context),
              child: const Text('Done'),
            ),
          ]),
        ),
      ),
    );
  }
}

/// The quick sort (decisions 14 and 15 in docs/NEXT-PLAN.md): one card at a time, Know it or
/// Not sure, in the same card look as a session. Each answer is saved at once, so Conor can stop
/// whenever he likes and carry on later. It never touches the day's new-card allowance.
class QuickSortScreen extends StatefulWidget {
  const QuickSortScreen({super.key, required this.cards, this.clock, this.audio});

  /// Words still to sort, from [FlashcardStore.sortCandidates].
  final List<FlashCard> cards;
  final DateTime Function()? clock;

  /// Speech for the play button; on-device TTS when null.
  final AudioService? audio;

  @override
  State<QuickSortScreen> createState() => _QuickSortScreenState();
}

class _QuickSortScreenState extends State<QuickSortScreen> {
  int _i = 0, _knew = 0, _unsure = 0;
  bool _shown = false;
  bool _busy = false;
  AudioService? _audio;

  DateTime _now() => (widget.clock ?? DateTime.now)();
  bool get _done => _i >= widget.cards.length;

  @override
  void dispose() {
    final a = _audio;
    if (a != null) {
      a.stop();
      if (widget.audio == null) a.dispose();
    }
    super.dispose();
  }

  Future<void> _say(String text) async {
    final a = _audio ??= widget.audio ?? TtsAudioService();
    final speed = context.read<LearnerStore>().ttsSpeed;
    await a.stop();
    if (await a.init()) await a.speak(text, speed: speed);
  }

  Future<void> _answer({required bool knowIt}) async {
    if (_busy || _done) return;
    _busy = true;
    try {
      final card = widget.cards[_i];
      final learner = context.read<LearnerStore>();
      await context.read<FlashcardStore>().sortAnswer(card, knowIt: knowIt, now: _now());
      if (knowIt) await learner.markKnown(card.word);
      if (mounted) {
        setState(() {
          if (knowIt) {
            _knew++;
          } else {
            _unsure++;
          }
          _i++;
          _shown = false;
        });
      }
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return _end(context);
    final c = context.dc;
    final t = Theme.of(context).textTheme;
    final n = widget.cards.length;
    final card = widget.cards[_i];
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.lg));
    const size = Size.fromHeight(60);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
            key: const Key('close-sort'),
            icon: const Icon(Icons.close),
            tooltip: 'Close. Your answers are kept.',
            onPressed: () => Navigator.pop(context)),
        title: Text('Quick sort · ${_i + 1} of $n',
            key: const Key('sort-count'), style: t.titleSmall?.copyWith(color: c.inkMuted)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(Sizes.progressThin),
          child: GildedProgress(value: _i / n, height: Sizes.progressThin),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Sizes.maxContent),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) => SingleChildScrollView(
                    padding: const EdgeInsets.all(Space.x4),
                    child: _CardFace(
                      key: ValueKey('sort-card-$_i'),
                      card: card,
                      shown: _shown,
                      showNew: false,
                      minHeight: (box.maxHeight - 2 * Space.x4).clamp(0.0, double.infinity),
                      onShow: () => setState(() => _shown = true),
                      onSay: _say,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(Space.x4, 0, Space.x4, Space.x4),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: _controlsHeight),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      ExcludeSemantics(
                        child: Text(_shown ? ' ' : 'Tap the card to check the meaning',
                            style: t.bodySmall?.copyWith(color: c.inkMuted)),
                      ),
                      const SizedBox(height: Space.x2),
                      Row(children: [
                        Expanded(
                          child: OutlinedButton(
                            key: const Key('sort-unsure'),
                            style: OutlinedButton.styleFrom(minimumSize: size, shape: shape),
                            onPressed: () => _answer(knowIt: false),
                            child: const Text('Not sure'),
                          ),
                        ),
                        const SizedBox(width: Space.x2),
                        Expanded(
                          child: FilledButton(
                            key: const Key('sort-know'),
                            style: FilledButton.styleFrom(minimumSize: size, shape: shape),
                            onPressed: () => _answer(knowIt: true),
                            child: const Text('Know it'),
                          ),
                        ),
                      ]),
                    ]),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _end(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.dc;
    final line = _unsure == 0
        ? 'All sorted. You knew every one.'
        : _unsure == 1
            ? 'All sorted. One word joins your new cards.'
            : 'All sorted. $_unsure words join your new cards.';
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.close), tooltip: 'Close', onPressed: () => Navigator.pop(context)),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Sizes.maxContent),
          child: ListView(key: const Key('sort-end'), padding: const EdgeInsets.all(Space.x4), children: [
            GuideAvatar(size: AvatarSize.large, pose: GuidePose.delighted, line: 'Gut gemacht! $line'),
            const SizedBox(height: Space.x4),
            Text('Know it: $_knew · Not sure: $_unsure',
                key: const Key('sort-tally'), textAlign: TextAlign.center, style: t.bodyMedium?.copyWith(color: c.inkMuted)),
            const SizedBox(height: Space.x8),
            FilledButton(
              key: const Key('sort-done'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(Sizes.buttonTall)),
              onPressed: () => Navigator.pop(context),
              child: const Text('Done'),
            ),
          ]),
        ),
      ),
    );
  }
}

/// A card's word as shown ("das U-Boot"), the noun in its gender colour.
class _HeadWord extends StatelessWidget {
  const _HeadWord({required this.card, required this.fallback, required this.style});
  final FlashCard? card;
  final String fallback;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final colour = context.genders.forArticle(card?.art) ?? context.dc.ink;
    return Text(card?.shown ?? fallback, style: style.copyWith(color: colour));
  }
}

class _CardFace extends StatelessWidget {
  const _CardFace(
      {super.key,
      required this.card,
      required this.shown,
      required this.onShow,
      required this.onSay,
      this.showNew = true,
      this.minHeight = 0});
  final FlashCard card;
  final bool shown;

  /// Shows "New" on a card not yet started. Off in the quick sort, where every card is new.
  final bool showNew;

  /// The card is at least this tall, with the word in the middle.
  final double minHeight;
  final VoidCallback onShow;
  final Future<void> Function(String) onSay;

  @override
  Widget build(BuildContext context) {
    final c = context.dc;
    final t = Theme.of(context).textTheme;
    final still = MediaQuery.disableAnimationsOf(context);
    final motion = still ? Duration.zero : Motion.standard;
    final word = card.shown;
    final sub = card.sub ?? '';
    final gloss = card.gloss ?? '';
    final source = switch (card.deck) {
      FlashDeck.story => 'Story word',
      FlashDeck.a1 => 'A1',
    };
    final s = card.latest ?? card.first;
    final bare = card.art != null && word.startsWith('${card.art} ') ? word.substring(card.art!.length + 1) : word;
    // The label row is laid over the top of the card and takes no space, so the word is centred
    // on the whole card.
    final face = GildedPanel(
      key: const Key('card-panel'),
      topEdge: true,
      padding: const EdgeInsets.all(Space.x5),
      child: Stack(children: [
      ConstrainedBox(
        constraints: BoxConstraints(minHeight: (minHeight - 2 * Space.x5).clamp(0.0, double.infinity)),
        child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
        Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Clear of the label row once the answer's extra lines make the block tall.
        SizedBox(height: shown ? Space.x6 : 0),
        Semantics(
          label: shown ? [word, if (sub.isNotEmpty) sub, gloss].join(', ') : word,
          excludeSemantics: true,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: _HeadWord(
                card: card,
                fallback: card.word,
                style: context.type.sheetWord.copyWith(fontSize: shown ? 40 : 48),
              ),
            ),
          ),
        ),
        AnimatedSwitcher(
          duration: motion,
          child: !shown
              ? const SizedBox(key: ValueKey('front'))
              : Column(key: const ValueKey('back'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const SizedBox(height: Space.x2),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    if (sub.isNotEmpty)
                      Flexible(
                        child: ExcludeSemantics(
                          child: Text(sub,
                              key: const Key('card-forms'),
                              textAlign: TextAlign.center,
                              style: context.type.sheetForms.copyWith(
                                  color: card.art != null && sub.startsWith('die ') ? context.genders.plural : c.inkMuted)),
                        ),
                      ),
                    const SizedBox(width: Space.x2),
                    _PlayButton(key: const Key('play-word'), label: 'Play $word', onPressed: () => onSay(word)),
                  ]),
                  const SizedBox(height: Space.x2),
                  ExcludeSemantics(
                    child: Text(gloss,
                        key: const Key('card-gloss'), textAlign: TextAlign.center, style: t.bodyLarge?.copyWith(fontSize: 17)),
                  ),
                  if (s != null && s.de.isNotEmpty) ...[
                    const SizedBox(height: Space.x5),
                    Divider(color: c.divider, height: 1),
                    const SizedBox(height: Space.x4),
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                        child: _Sentence(text: s.de, word: s.form ?? bare),
                      ),
                      _PlayButton(key: const Key('play-sentence'), label: 'Play the sentence', onPressed: () => onSay(s.de)),
                    ]),
                    if (s.en.isNotEmpty) ...[
                      const SizedBox(height: Space.x1),
                      Text(s.en, style: t.bodyMedium?.copyWith(color: c.inkMuted)),
                    ],
                  ],
                ]),
        ),
        ]),
      ]),
      ),
      Positioned(
        top: 0,
        left: 0,
        right: 0,
        child: Row(children: [
          Expanded(child: Text(source, style: t.labelMedium?.copyWith(color: c.inkMuted))),
          const SizedBox(width: Space.x2),
          if (showNew && card.isNew) Text('New', key: const Key('card-new'), style: t.labelMedium?.copyWith(color: c.accent)),
        ]),
      ),
      ]),
    );
    if (shown) return face;
    return Semantics(
      button: true,
      label: 'Show answer',
      onTap: onShow,
      child: GestureDetector(key: const Key('card-face'), behavior: HitTestBehavior.opaque, onTap: onShow, child: face),
    );
  }
}

/// The story sentence, with the word marked by the lamp glow and a gold underline.
class _Sentence extends StatelessWidget {
  const _Sentence({required this.text, required this.word});
  final String text, word;

  @override
  Widget build(BuildContext context) {
    final c = context.dc;
    final style = context.type.sentence.copyWith(fontSize: 17, color: c.ink);
    final at = word.isEmpty ? -1 : text.indexOf(word);
    if (at < 0) return Text(text, style: style);
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: text.substring(0, at)),
        TextSpan(
          text: word,
          style: TextStyle(
            backgroundColor: c.highlight.withValues(alpha: Tint.selectedWord),
            decoration: TextDecoration.underline,
            decorationColor: c.accent,
            decorationThickness: Sizes.wordUnderline,
          ),
        ),
        TextSpan(text: text.substring(at + word.length)),
      ]),
      key: const Key('card-sentence'),
      style: style,
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({super.key, required this.label, required this.onPressed});
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: label,
        constraints: const BoxConstraints.tightFor(width: Sizes.touchTarget, height: Sizes.touchTarget),
        style: IconButton.styleFrom(side: BorderSide(color: context.dc.outline)),
        icon: const Icon(Icons.volume_up_outlined),
        onPressed: onPressed,
      );
}
