import 'package:material_ui/material_ui.dart';

import '../../core/models/story.dart';
import '../../core/theme/theme.dart';

/// What a screen reader says for a word: "fährt, fahren, to go".
String wordLabel(Word word) => [
      word.text,
      if (word.differsFromHead || word.lemma.art != null) word.lemma.display,
      if (word.gloss.isNotEmpty) word.gloss,
    ].join(', ');

/// The colour of a word in story text: a noun in its gender colour (amber when plural) when
/// [genderColours] is on, otherwise ink.
Color wordColour(BuildContext context, Word word, {required bool genderColours}) {
  final ink = Theme.of(context).colorScheme.onSurface;
  if (!genderColours) return ink;
  return context.genders.forArticle(word.lemma.art, isPlural: word.plural) ?? ink;
}

/// A sentence's tokens as unbreakable units: each run of tokens between spaces (a word with the
/// punctuation that touches it, such as „Hier or gekocht.“). Spaces themselves are dropped; the
/// caller lays the units out with a gap between them.
List<List<Token>> unitsOf(List<Token> tokens) {
  final out = <List<Token>>[];
  var cur = <Token>[];
  for (final t in tokens) {
    if (t.isSpace) {
      if (cur.isNotEmpty) out.add(cur);
      cur = <Token>[];
    } else {
      cur.add(t);
    }
  }
  if (cur.isNotEmpty) out.add(cur);
  return out;
}

/// One tappable word, coloured by gender when that's on. The word last tapped stays marked (lamp
/// glow, gold underline) while its card is open: [showWordSheet] clears [WordView.selection] when
/// the card closes.
class WordView extends StatefulWidget {
  const WordView({super.key, required this.word, required this.genderColours, required this.onTap, this.style});
  final Word word;
  final bool genderColours;
  final VoidCallback onTap;

  /// Defaults to the reader style.
  final TextStyle? style;

  /// The tapped word on screen, if any (one at a time, app-wide).
  static final selection = ValueNotifier<Object?>(null);

  @override
  State<WordView> createState() => _WordViewState();
}

class _WordViewState extends State<WordView> {
  void _tap() {
    WordView.selection.value = this;
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.dc;
    final word = widget.word;
    final text = Text(word.text,
        style: (widget.style ?? context.type.reader)
            .copyWith(color: wordColour(context, word, genderColours: widget.genderColours)));
    final padded = Padding(padding: const EdgeInsets.symmetric(horizontal: Space.wordGap), child: text);
    final marked = ValueListenableBuilder<Object?>(
      valueListenable: WordView.selection,
      child: padded,
      builder: (context, selected, child) {
        if (selected != this) return child!;
        return Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
            child: DecoratedBox(
              key: const ValueKey('word-selected'),
              decoration: BoxDecoration(
                color: c.highlight.withValues(alpha: Tint.selectedWord),
                borderRadius: BorderRadius.circular(Radii.sm),
              ),
            ),
          ),
          child!,
          Positioned(
              left: 0, right: 0, bottom: 0, height: Sizes.wordUnderline, child: ColoredBox(color: c.accent)),
        ]);
      },
    );
    return Semantics(
      button: true,
      label: wordLabel(word),
      onTapHint: 'show meaning',
      onTap: _tap,
      excludeSemantics: true,
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _tap, child: marked),
    );
  }
}

/// Punctuation, or a word in no lexicon, in story text. Punctuation alone is hidden from screen
/// readers: on its own it is noise.
class PunctView extends StatelessWidget {
  const PunctView(this.text, {super.key, this.style});
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final t = Text(text,
        style: (style ?? context.type.reader).copyWith(color: Theme.of(context).colorScheme.onSurface));
    return RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(text) ? t : ExcludeSemantics(child: t);
  }
}
