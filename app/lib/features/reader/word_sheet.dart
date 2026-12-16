import 'package:material_ui/material_ui.dart';

import '../../core/models/story.dart';
import '../../core/theme/theme.dart';
import '../common/cefr_stamp.dart';
import 'word_view.dart';

/// The word card (previews/german-reader.html): the dictionary form with its article in the
/// gender colour, the plural or verb forms, the CEFR stamp, the meaning, the form the story used,
/// Saved, the sentence and its translation, and Report a mistake.
/// Tapping the word already saved it, so the card says so instead of offering a button.
Future<void> showWordSheet(
  BuildContext context, {
  required Word word,
  required Sentence sentence,
}) {
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(Space.x6, 0, Space.x6, Space.x6),
      child: WordCard(word: word, sentence: sentence, onReport: () {
        Navigator.pop(ctx);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Thanks, we’ll check it.')));
      }),
    ),
  ).whenComplete(() => WordView.selection.value = null);
}

/// The card's contents, also used on its own in tests.
class WordCard extends StatelessWidget {
  const WordCard({super.key, required this.word, required this.sentence, this.onReport});
  final Word word;
  final Sentence sentence;
  final VoidCallback? onReport;

  @override
  Widget build(BuildContext context) {
    final c = context.dc;
    final t = Theme.of(context).textTheme;
    final ink = Theme.of(context).colorScheme.onSurface;
    final e = word.lemma;
    final genders = context.genders;
    final headColour = genders.forArticle(e.art, isPlural: e.pluralOnly) ?? ink;
    final sub = e.subline;
    final labels = [
      if (e.isName) 'Name' else if (e.isNew) 'New word' else if (e.cefr != null) e.cefr!,
    ];
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(e.display, key: const Key('word-head'), style: context.type.sheetWord.copyWith(color: headColour)),
            if (sub != null)
              Padding(
                padding: const EdgeInsets.only(top: Space.x0_5),
                child: Text(sub,
                    key: const Key('word-forms'),
                    style: context.type.sheetForms.copyWith(color: e.isNoun && e.hasPlural ? genders.plural : c.inkMuted)),
              ),
          ]),
        ),
        if (!e.isName && !e.isNew && CefrStamp.canDraw(e.cefr)) ...[
          const SizedBox(width: Space.x3),
          CefrStamp(level: e.cefr!),
        ],
      ]),
      const SizedBox(height: Space.x2),
      Text(word.gloss, key: const Key('word-gloss'), style: t.bodyLarge?.copyWith(fontSize: 18)),
      if (word.differsFromHead)
        Padding(
          padding: const EdgeInsets.only(top: Space.x0_5),
          child: Text('In the story: ${word.text}',
              key: const Key('word-in-story'), style: t.bodyMedium?.copyWith(color: c.inkMuted)),
        ),
      const SizedBox(height: Space.x1_5),
      Row(children: [
        // The label takes the room that's left, so large text wraps it instead of overflowing.
        Expanded(
          child: labels.isEmpty
              ? const SizedBox.shrink()
              : Text(labels.join(' · '), key: const Key('word-labels'), style: t.labelMedium?.copyWith(color: c.inkMuted)),
        ),
        // Names make no flashcard, so they aren't "Saved".
        if (!e.isName) ...[
          Icon(Icons.check, size: Sizes.iconSm, color: c.success),
          const SizedBox(width: Space.x1),
          Text('Saved', key: const Key('word-saved'), style: t.labelMedium?.copyWith(color: c.success)),
        ],
      ]),
      const SizedBox(height: Space.x3),
      const Divider(),
      const SizedBox(height: Space.x3),
      // The sentence the word came from, in ink: brand colours never colour story text.
      Text(sentence.de, key: const Key('word-sentence'), style: context.type.sentence.copyWith(color: ink)),
      if (sentence.en.isNotEmpty) Text(sentence.en, style: t.bodyMedium?.copyWith(color: c.inkMuted)),
      const SizedBox(height: Space.x3),
      TextButton(
        onPressed: onReport,
        child: Text('Report a mistake', style: TextStyle(color: c.inkMuted)),
      ),
    ]);
  }
}
