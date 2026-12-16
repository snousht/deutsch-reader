import 'package:deutsch_reader/core/models/lexicon.dart';
import 'package:deutsch_reader/core/models/story.dart';
import 'package:deutsch_reader/core/theme/theme.dart';
import 'package:deutsch_reader/features/reader/word_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('tokens carry the warm-study direction (docs/VISUAL-DIRECTION.md)', () {
    test('colour roles: inkstone, cream ink, cinnabar, silk gold, jade', () {
      const l = DongpoColors.light, d = DongpoColors.dark;
      expect(d.page, const Color(0xFF0E0D0C));
      expect(d.surface, const Color(0xFF1A1816));
      expect(d.surfaceRaised, const Color(0xFF232019));
      expect(d.control, const Color(0xFF2C2820));
      expect(d.bar, const Color(0xFF141312));
      expect(d.ink, const Color(0xFFECE7DF));
      expect(d.primary, const Color(0xFFB8432E));
      expect(d.accent, const Color(0xFFD4B262));
      expect(d.success, const Color(0xFF86C7A4));
      expect(l.page, const Color(0xFFF8F3EA));
      expect(l.primary, const Color(0xFFB3301D));
      expect(l.accent, const Color(0xFF80611A));
      // No red text: text and outlined buttons use the ink colour in both modes.
      expect(d.primaryText, d.ink);
      expect(l.primaryText, l.ink);
    });

    test('tints stay low enough for gender colours to read on them', () {
      expect(Tint.readAloud, lessThanOrEqualTo(.14));
      expect(Tint.selectedWord, lessThanOrEqualTo(.14));
      expect(Tint.successFill, lessThanOrEqualTo(.12));
      expect(Tint.attentionFill, 0, reason: 'a wrong answer gets an edge and a cross, no fill');
    });

    test('type sizes', () {
      const t = DongpoType.standard;
      expect(t.reader.fontSize, 20);
      expect(t.question.fontSize, 22);
      expect(t.sheetWord.fontSize, 34);
      expect(t.option.fontSize, 18);
      expect(t.tag.fontSize, 13);
    });
  });

  test('both themes register every token extension', () {
    for (final theme in [DongpoTheme.light(), DongpoTheme.dark()]) {
      expect(theme.extension<DongpoColors>(), isNotNull);
      expect(theme.extension<GenderColours>(), isNotNull);
      expect(theme.extension<DongpoType>(), isNotNull);
      expect(theme.colorScheme.primary, theme.extension<DongpoColors>()!.primary);
      expect(theme.scaffoldBackgroundColor, theme.extension<DongpoColors>()!.page);
    }
  });

  test('gender colours are their own set, apart from the role colours', () {
    for (final (g, colours) in [
      (GenderColours.light, DongpoColors.light),
      (GenderColours.dark, DongpoColors.dark),
    ]) {
      final all = [g.der, g.die, g.das, g.plural];
      expect(all.toSet(), hasLength(4), reason: 'der, die, das and plural each need their own colour');
      for (final role in [colours.primary, colours.accent, colours.success, colours.ink, colours.inkMuted]) {
        expect(all, isNot(contains(role)), reason: 'a role colour must not reuse a gender colour');
      }
      expect(g.forArticle('der'), g.der);
      expect(g.forArticle('die'), g.die);
      expect(g.forArticle('das'), g.das);
      expect(g.forArticle('das', isPlural: true), g.plural);
      expect(g.forArticle(null), isNull);
    }
  });

  test('lerp blends between themes instead of snapping', () {
    final mid = DongpoColors.light.lerp(DongpoColors.dark, .5);
    expect(mid.primary, Color.lerp(DongpoColors.light.primary, DongpoColors.dark.primary, .5));
    expect(mid.page, isNot(DongpoColors.light.page));
    expect(mid.page, isNot(DongpoColors.dark.page));
    expect(DongpoColors.light.lerp(DongpoColors.dark, 0).primary, DongpoColors.light.primary);
    expect(DongpoColors.light.lerp(DongpoColors.dark, 1).primary, DongpoColors.dark.primary);

    final g = GenderColours.light.lerp(GenderColours.dark, .5);
    expect(g.die, Color.lerp(GenderColours.light.die, GenderColours.dark.die, .5));

    final big = DongpoType.standard.copyWith(reader: const TextStyle(fontSize: 30, height: 1.6));
    expect(DongpoType.standard.lerp(big, .5).reader.fontSize, 25);
  });

  testWidgets('a story noun takes its size from the theme and its gender colour', (t) async {
    const boot = Lemma(id: 'U-Boot', head: 'U-Boot', art: 'das', pos: 'noun', plural: 'U-Boote', gloss: 'submarine');
    final custom = DongpoTheme.light().copyWith(extensions: [
      DongpoColors.light,
      GenderColours.light,
      DongpoType.standard.copyWith(reader: const TextStyle(fontSize: 30, height: 1.6)),
    ]);
    Future<Text> pump(Word w, bool on) async {
      await t.pumpWidget(MaterialApp(
        theme: custom,
        home: Scaffold(body: WordView(word: w, genderColours: on, onTap: () {})),
      ));
      return t.widget<Text>(find.text(w.text));
    }

    final one = await pump(Word('U-Boot', boot, 'submarine'), true);
    expect(one.style?.fontSize, 30);
    expect(one.style?.color, GenderColours.light.das);
    final many = await pump(Word('U-Boote', boot, 'submarine', plural: true), true);
    expect(many.style?.color, GenderColours.light.plural);
    final off = await pump(Word('U-Boot', boot, 'submarine'), false);
    expect(off.style?.color, isNot(GenderColours.light.das));
  });

  test('square corners everywhere except the round things (9 Dec 2026)', () {
    for (final r in [Radii.hairline, Radii.xs, Radii.sm, Radii.md, Radii.lg, Radii.card, Radii.sheet, Radii.fab, Radii.pill]) {
      expect(r, 0);
    }
    expect(Radii.round, greaterThan(0), reason: 'the play button stays round');
  });

  test('gold leaf: the agreed five-stop gradient and the seal red', () {
    expect(Gild.gradient.colors, const [
      Color(0xFF9C7A32), Color(0xFFE9CF85), Color(0xFFC29A45), Color(0xFFF2DC9A), Color(0xFFA9873C),
    ]);
    expect(Gild.sealRed, const Color(0xFFC9503A));
  });
}
