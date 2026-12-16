import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/data/learner_store.dart';
import '../../core/models/story.dart';
import '../../core/theme/theme.dart';
import '../common/gild.dart';
import '../guide/guide_avatar.dart';
import '../reader/word_view.dart' show PunctView, wordColour, wordLabel;

/// Where the learner goes after the quiz.
enum QuizExit {
  /// Back to the story: ✕, system back, or "Read again".
  story,

  /// "Back to library".
  library,

  /// "Next story": the library opens the next unread story.
  next,

  /// "Continue": the library opens the next episode of this story's series.
  continueSeries,
}

/// CONTRACT (owned by the quiz work group): opens the end-of-story quiz.
/// Records the score via LearnerStore.recordQuiz. An empty quiz goes straight back to the library.
/// [canContinue]: a next episode exists, so the result offers "Continue".
Future<QuizExit> openQuiz(BuildContext context, Story story, {bool canContinue = false}) async {
  if (story.quiz.isEmpty) return QuizExit.library;
  final exit = await Navigator.of(context).push<QuizExit>(
    MaterialPageRoute(
        fullscreenDialog: true, builder: (_) => QuizScreen(story: story, canContinue: canContinue)),
  );
  return exit ?? QuizExit.story;
}

/// The question as plain text, for the missed-questions list.
String questionText(Story story, QuizItem item) => item.de;

/// The guide's line for a score. Kind at every level, never guilt-tripping.
({String line, GuidePose pose}) quizVerdict(int correct, int total) {
  if (total > 0 && correct == total) {
    return (line: 'Sehr gut! Every answer right.', pose: GuidePose.delighted);
  }
  if (total > 0 && correct * 2 >= total) {
    return (line: 'Good reading. The rest will come.', pose: GuidePose.reading);
  }
  return (line: 'Read it again. It gets easier.', pose: GuidePose.bow);
}

class QuizScreen extends StatefulWidget {
  const QuizScreen({super.key, required this.story, this.canContinue = false});
  final Story story;

  /// The story's series has a next episode: offer "Continue" in place of "Next story".
  final bool canContinue;

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  int _index = 0;
  int _correct = 0;
  int? _picked; // option chosen for the current question
  Offset? _tapPoint; // where the learner touched the option, for the ink spread
  bool _showEnglish = false;
  int? _glossKey; // index of the question token whose gloss popup is open
  bool _finished = false;
  final _missed = <int>[]; // questions answered wrongly, in order

  List<QuizItem> get _quiz => widget.story.quiz;
  QuizItem get _item => _quiz[_index];
  bool get _answered => _picked != null;

  void _pick(int i) {
    if (_answered) return;
    setState(() {
      _picked = i;
      if (i == _item.answer) {
        _correct++;
      } else {
        _missed.add(_index);
      }
    });
  }

  Future<void> _next() async {
    if (_index + 1 < _quiz.length) {
      setState(() {
        _index++;
        _picked = null;
        _tapPoint = null;
        _showEnglish = false;
        _glossKey = null;
      });
      return;
    }
    final store = context.read<LearnerStore>();
    setState(() {
      _finished = true;
      _glossKey = null;
    });
    try {
      await store.recordQuiz(widget.story.id, _correct, total: _quiz.length);
    } catch (_) {
      // Saving the score must never break the result card.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Close',
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(QuizExit.story),
        ),
        title: Text(_finished ? 'Quiz · Result' : 'Quiz ${_index + 1}/${_quiz.length}'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Sizes.maxContent),
            child: AnimatedSwitcher(
              duration: Motion.of(context, Motion.standard),
              child: _finished ? _result(context) : _question(context),
            ),
          ),
        ),
      ),
    );
  }

  Widget _question(BuildContext context) {
    final c = context.dc;
    final learner = context.watch<LearnerStore>();
    final item = _item;
    final last = _index + 1 == _quiz.length;
    return ListView(
      key: ValueKey('q$_index'),
      padding: const EdgeInsets.fromLTRB(Space.x5, Space.x3, Space.x5, Space.x6),
      children: [
        // Gold leaf. The value must stay numeric (Flutter checks it), so the words go in the label.
        GildedProgress(
          value: (_index + (_answered ? 1 : 0)) / _quiz.length,
          semanticsLabel: 'Question ${_index + 1} of ${_quiz.length}',
        ),
        const SizedBox(height: Space.x2),
        // The bar's label already says this to a screen reader.
        ExcludeSemantics(
          child: Text('Question ${_index + 1} of ${_quiz.length}',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(color: c.inkMuted)),
        ),
        const SizedBox(height: Space.x4),
        _QuestionText(
          tokens: item.tokens,
          story: widget.story,
          genderColours: learner.genderColours,
          selectedKey: _glossKey,
          onTapWord: (key) => setState(() => _glossKey = _glossKey == key ? null : key),
        ),
        _glossPopup(context),
        const SizedBox(height: Space.x2),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(() => _showEnglish = !_showEnglish),
            icon: Icon(_showEnglish ? Icons.visibility_off_outlined : Icons.translate, size: Sizes.iconMd),
            label: Text(_showEnglish ? 'Hide English' : 'Show English'),
          ),
        ),
        if (_showEnglish)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.x2),
            child: Text(item.en, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: c.inkMuted)),
          ),
        const SizedBox(height: Space.x2),
        for (var i = 0; i < item.options.length; i++) ...[
          _optionButton(context, i, item.options[i]),
          const SizedBox(height: Space.x3),
        ],
        if (_answered) ...[
          const SizedBox(height: Space.x1), // the marks on the options say it all
          FilledButton(
            onPressed: _next,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(Sizes.buttonTall)),
            child: Text(last ? 'See result' : 'Next'),
          ),
        ],
      ],
    );
  }

  Widget _glossPopup(BuildContext context) {
    final key = _glossKey;
    if (key == null) return const SizedBox.shrink();
    final c = context.dc;
    final toks = _item.tokens;
    final w = key >= 0 && key < toks.length ? widget.story.resolve(toks[key]) : null;
    if (w == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: Space.x2),
      child: Container(
        key: const ValueKey('quiz-gloss'),
        padding: const EdgeInsets.symmetric(horizontal: Space.x3_5, vertical: Space.x2_5),
        color: c.surfaceRaised,
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: Space.x2_5,
          runSpacing: Space.x1,
          children: [
            Text(w.lemma.display,
                style: context.type.glossWord.copyWith(color: context.genders.forArticle(w.lemma.art) ?? c.ink)),
            if (w.lemma.subline != null)
              Text(w.lemma.subline!, style: context.type.glossForms.copyWith(color: c.inkMuted)),
            if (w.gloss.isNotEmpty) Text(w.gloss, style: Theme.of(context).textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }

  Widget _optionButton(BuildContext context, int i, String label) {
    final c = context.dc;
    final t = Theme.of(context).textTheme;
    final isAnswer = i == _item.answer;
    final isPicked = i == _picked;
    // Flat panels, no outlines. Right: a soft jade fill and a tick. Wrong: a cinnabar left edge and a
    // cross, no fill and no red text; the mark says "Your answer" in muted ink. The option's text stays ink.
    final right = _answered && isAnswer, wrong = _answered && isPicked && !isAnswer;
    final fill = right ? Color.alphaBlend(c.success.withValues(alpha: Tint.successFill), c.surface) : c.surface;
    final Widget? mark = right
        ? _OptionMark(icon: Icons.check_circle, text: 'Right', colour: c.success)
        : (wrong ? _OptionMark(icon: Icons.cancel, text: 'Your answer', colour: c.inkMuted) : null);
    return Semantics(
      button: true,
      enabled: !_answered,
      label: _answered ? (isAnswer ? '$label, correct answer' : (isPicked ? '$label, your answer, incorrect' : label)) : label,
      // excludeSemantics hides the InkWell's own action, so the tap is given here.
      onTap: _answered ? null : () => _pick(i),
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('opt$i'),
        onTapDown: _answered ? null : (d) => _tapPoint = d.localPosition,
        onTap: _answered ? null : () => _pick(i),
        child: Ink(
          color: fill,
          child: ClipRect(
            child: Stack(children: [
              // The app's one animation: jade ink spreading from the tap point when the learner picks
              // the right answer. Under reduced motion it doesn't run; the fill is there at once.
              if (right && isPicked) Positioned.fill(child: _InkSpread(origin: _tapPoint, colour: c.success)),
              if (wrong)
                Positioned(
                    key: const ValueKey('wrong-edge'),
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: Sizes.wrongEdge,
                    child: ColoredBox(color: c.attention)),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: Sizes.option),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.x4, vertical: Space.x3),
                  child: Row(children: [
                    Expanded(child: Text(label, style: context.type.option.copyWith(color: c.ink))),
                    if (mark != null) ...[
                      const SizedBox(width: Space.x2),
                      Flexible(child: DefaultTextStyle.merge(style: t.bodyMedium, child: mark)),
                    ],
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _result(BuildContext context) {
    final c = context.dc;
    final t = Theme.of(context).textTheme;
    final v = quizVerdict(_correct, _quiz.length);
    // The main button follows the score: well understood, move on; otherwise read it again.
    final passed = _quiz.isNotEmpty && _correct * 2 >= _quiz.length;
    final size = const Size.fromHeight(Sizes.buttonTall);
    void next(QuizExit e) => Navigator.of(context).pop(e);
    // In a series with a next episode, moving on means continuing it.
    final (moveKey, moveExit, moveLabel) = widget.canContinue
        ? (const Key('continue-series'), QuizExit.continueSeries, 'Continue')
        : (const Key('next-story'), QuizExit.next, 'Next story');
    final nextButton = (bool main) => main
        ? FilledButton(
            key: moveKey,
            onPressed: () => next(moveExit),
            style: FilledButton.styleFrom(minimumSize: size),
            child: Text(moveLabel))
        : OutlinedButton(
            key: moveKey,
            onPressed: () => next(moveExit),
            style: OutlinedButton.styleFrom(minimumSize: size),
            child: Text(moveLabel));
    final againButton = (bool main) => main
        ? FilledButton(
            key: const Key('read-again'),
            onPressed: () => next(QuizExit.story),
            style: FilledButton.styleFrom(minimumSize: size),
            child: const Text('Read again'))
        : OutlinedButton(
            key: const Key('read-again'),
            onPressed: () => next(QuizExit.story),
            style: OutlinedButton.styleFrom(minimumSize: size),
            child: const Text('Read again'));
    return ListView(
      key: const ValueKey('result'),
      padding: const EdgeInsets.fromLTRB(Space.x5, Space.x8, Space.x5, Space.x6),
      children: [
        Center(child: GuideAvatar(size: AvatarSize.medium, pose: v.pose)),
        const SizedBox(height: Space.x3),
        Center(
          child: Semantics(
            label: '$_correct of ${_quiz.length} correct',
            excludeSemantics: true,
            // Neutral ink: the score is information, not a verdict.
            child: Text('$_correct / ${_quiz.length}', key: const ValueKey('score'), style: t.displayMedium),
          ),
        ),
        const SizedBox(height: Space.x1),
        Center(
          child: ExcludeSemantics(
            child: Text('$_correct of ${_quiz.length} correct', style: t.bodyMedium?.copyWith(color: c.inkMuted)),
          ),
        ),
        const SizedBox(height: Space.x4),
        GuideLine(v.line),
        if (_missed.isNotEmpty) ...[
          const SizedBox(height: Space.x6),
          const SectionHeading('To look at again'),
          const SizedBox(height: Space.x2),
          for (final qi in _missed)
            Container(
              key: ValueKey('missed-$qi'),
              // One stack of flat panels, a small gap between them.
              margin: const EdgeInsets.only(bottom: Space.x0_5),
              padding: const EdgeInsets.all(Space.x3_5),
              color: c.surface,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(questionText(widget.story, _quiz[qi]), style: context.type.option),
                Text(_quiz[qi].en, style: t.bodyMedium?.copyWith(color: c.inkMuted)),
                const SizedBox(height: Space.x1),
                // A jade tick marks the right answer; the answer itself stays ink (brand colours never
                // colour German).
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(
                    padding: const EdgeInsets.only(top: Space.x0_5),
                    child: ExcludeSemantics(child: Icon(Icons.check, size: Sizes.iconMd, color: c.success)),
                  ),
                  const SizedBox(width: Space.x1_5),
                  Expanded(
                    child: Text(
                        'Answer: ${_quiz[qi].options[_quiz[qi].answer]}',
                        style: t.bodyLarge),
                  ),
                ]),
              ]),
            ),
        ],
        const SizedBox(height: Space.x8),
        passed ? nextButton(true) : againButton(true),
        const SizedBox(height: Space.x2),
        passed ? againButton(false) : nextButton(false),
        const SizedBox(height: Space.x2),
        TextButton(
          key: const Key('done'),
          onPressed: () => next(QuizExit.library),
          style: TextButton.styleFrom(minimumSize: size),
          child: const Text('Back to library'),
        ),
      ],
    );
  }
}

/// The tick or cross on an answered option, with its word.
class _OptionMark extends StatelessWidget {
  const _OptionMark({required this.icon, required this.text, required this.colour});
  final IconData icon;
  final String text;
  final Color colour;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: colour, size: Sizes.iconMd),
        const SizedBox(width: Space.x1),
        Flexible(child: Text(text, style: TextStyle(color: colour))),
      ]);
}

/// Jade ink spreading from [origin] (the option's centre when null) across the option it's clipped to,
/// then settling into the option's own soft fill. Over at once under reduced motion.
class _InkSpread extends StatelessWidget {
  const _InkSpread({required this.origin, required this.colour});
  final Offset? origin;
  final Color colour;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        key: const ValueKey('ink-spread'),
        tween: Tween(begin: 0, end: 1),
        duration: Motion.of(context, Motion.inkSpread),
        curve: Motion.inkSpreadCurve,
        builder: (context, v, _) => CustomPaint(painter: _InkPainter(origin, v, colour)),
      );
}

class _InkPainter extends CustomPainter {
  _InkPainter(this.origin, this.progress, this.colour);
  final Offset? origin;
  final double progress;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress >= 1) return;
    final o = origin ?? size.center(Offset.zero);
    // Far enough to reach the furthest corner.
    final reach = [Offset.zero, Offset(size.width, 0), Offset(0, size.height), Offset(size.width, size.height)]
        .map((p) => (p - o).distance)
        .reduce((a, b) => a > b ? a : b);
    // Full strength while it spreads, then it fades into the fill over the last 40%.
    final fade = progress < .6 ? 1.0 : 1 - (progress - .6) / .4;
    canvas.drawCircle(o, reach * progress, Paint()..color = colour.withValues(alpha: Tint.inkSpread * fade));
  }

  @override
  bool shouldRepaint(_InkPainter old) => old.progress != progress || old.origin != origin || old.colour != colour;
}

class _QuestionText extends StatelessWidget {
  const _QuestionText({
    required this.tokens,
    required this.story,
    required this.genderColours,
    required this.selectedKey,
    required this.onTapWord,
  });
  final List<Token> tokens;
  final Story story;
  final bool genderColours;
  final int? selectedKey;
  final void Function(int index) onTapWord;

  @override
  Widget build(BuildContext context) {
    final c = context.dc;
    final style = context.type.question;
    // Like the reader: each run of tokens between spaces is one unit, so punctuation stays with its
    // word. Punctuation is hidden from screen readers.
    final units = <Widget>[];
    var parts = <Widget>[];
    void close() {
      if (parts.isNotEmpty) units.add(parts.length == 1 ? parts.single : Row(mainAxisSize: MainAxisSize.min, children: parts));
      parts = <Widget>[];
    }

    for (var key = 0; key < tokens.length; key++) {
      final t = tokens[key];
      if (t.isSpace) {
        close();
        continue;
      }
      {
        final w = story.resolve(t);
        if (w == null) {
          parts.add(PunctView(t.w, style: style));
          continue;
        }
        parts.add(Semantics(
          button: true,
          label: wordLabel(w),
          onTapHint: 'show meaning',
          onTap: () => onTapWord(key),
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onTapWord(key),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: Space.x0_25, vertical: Space.x0_5),
              decoration: key == selectedKey
                  ? BoxDecoration(
                      color: c.highlight.withValues(alpha: Tint.selectedWord),
                      borderRadius: BorderRadius.circular(Radii.sm))
                  : null,
              child: Text(w.text,
                  style: style.copyWith(color: wordColour(context, w, genderColours: genderColours))),
            ),
          ),
        ));
      }
    }
    close();
    return Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: Space.wordSpace, children: units);
  }
}
