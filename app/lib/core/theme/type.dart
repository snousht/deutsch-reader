import 'package:material_ui/material_ui.dart';

/// The bundled fonts (assets/fonts, SIL Open Font License).
abstract final class BrandFonts {
  /// Titles, section headings, the quiz score and big numbers.
  static const display = 'Fraunces';

  /// Body text, buttons, labels.
  static const ui = 'SourceSans3';
}

/// Type styles for story text and for the few app-specific roles that the Material text theme
/// doesn't cover. UI text uses Theme.of(context).textTheme, which carries the brand fonts
/// (Fraunces for titles, Source Sans 3 for the rest; see theme.dart). Story text is Source Sans 3
/// too (the app's font family), so these styles set size, height and weight only. Colours are
/// applied where the style is used, from [DongpoColors] or [GenderColours].
/// Every size here still follows the system text scale, because Text applies it.
@immutable
class DongpoType extends ThemeExtension<DongpoType> {
  const DongpoType({
    required this.reader,
    required this.readerForms,
    required this.question,
    required this.sheetWord,
    required this.sheetForms,
    required this.sentence,
    required this.glossWord,
    required this.glossForms,
    required this.option,
    required this.tag,
    required this.seal,
  });

  /// Story text in the reader.
  final TextStyle reader;

  /// Small text beside story text (not used by the reader at present).
  final TextStyle readerForms;

  /// A quiz question.
  final TextStyle question;

  /// The large word at the top of the word sheet.
  final TextStyle sheetWord;

  /// Its plural or verb forms, under it.
  final TextStyle sheetForms;

  /// A story sentence quoted outside the reader (the word sheet).
  final TextStyle sentence;

  /// The word and its forms line in the quiz gloss popup.
  final TextStyle glossWord, glossForms;

  /// A quiz answer option.
  final TextStyle option;

  /// Level and status labels on library cards ("A2", "Read · Quiz 3/3").
  final TextStyle tag;

  /// The guide's seal glyph; its size is set by the avatar (half the seal's width).
  final TextStyle seal;

  static const standard = DongpoType(
    reader: TextStyle(fontSize: 20, height: 1.6),
    readerForms: TextStyle(fontSize: 11, height: 1.1),
    question: TextStyle(fontSize: 22, height: 1.45),
    sheetWord: TextStyle(fontSize: 34, fontWeight: FontWeight.w600, height: 1.15),
    sheetForms: TextStyle(fontSize: 18),
    sentence: TextStyle(fontSize: 16, height: 1.5),
    glossWord: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
    glossForms: TextStyle(fontSize: 15),
    option: TextStyle(fontSize: 18, height: 1.3),
    tag: TextStyle(fontSize: 13),
    seal: TextStyle(fontWeight: FontWeight.w700),
  );

  /// Reader text sizes S, M, L, XL as (story text, small text). M is the standard size.
  static const readerSizes = <(double, double)>[(18, 11), (20, 11), (24, 13), (28, 15)];
  static const readerSizeNames = ['Small', 'Medium', 'Large', 'Extra large'];

  /// These styles with the reader's story text at text size [step] (0 S ... 3 XL).
  DongpoType forReaderSize(int step) {
    final (zh, py) = readerSizes[step.clamp(0, readerSizes.length - 1)];
    return copyWith(
      reader: reader.copyWith(fontSize: zh),
      readerForms: readerForms.copyWith(fontSize: py),
    );
  }

  @override
  DongpoType copyWith({
    TextStyle? reader,
    TextStyle? readerForms,
    TextStyle? question,
    TextStyle? sheetWord,
    TextStyle? sheetForms,
    TextStyle? sentence,
    TextStyle? glossWord,
    TextStyle? glossForms,
    TextStyle? option,
    TextStyle? tag,
    TextStyle? seal,
  }) =>
      DongpoType(
        reader: reader ?? this.reader,
        readerForms: readerForms ?? this.readerForms,
        question: question ?? this.question,
        sheetWord: sheetWord ?? this.sheetWord,
        sheetForms: sheetForms ?? this.sheetForms,
        sentence: sentence ?? this.sentence,
        glossWord: glossWord ?? this.glossWord,
        glossForms: glossForms ?? this.glossForms,
        option: option ?? this.option,
        tag: tag ?? this.tag,
        seal: seal ?? this.seal,
      );

  @override
  DongpoType lerp(ThemeExtension<DongpoType>? other, double t) {
    if (other is! DongpoType) return this;
    TextStyle l(TextStyle a, TextStyle b) => TextStyle.lerp(a, b, t)!;
    return DongpoType(
      reader: l(reader, other.reader),
      readerForms: l(readerForms, other.readerForms),
      question: l(question, other.question),
      sheetWord: l(sheetWord, other.sheetWord),
      sheetForms: l(sheetForms, other.sheetForms),
      sentence: l(sentence, other.sentence),
      glossWord: l(glossWord, other.glossWord),
      glossForms: l(glossForms, other.glossForms),
      option: l(option, other.option),
      tag: l(tag, other.tag),
      seal: l(seal, other.seal),
    );
  }
}
