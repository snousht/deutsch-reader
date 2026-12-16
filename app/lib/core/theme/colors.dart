import 'package:material_ui/material_ui.dart';

/// Colours by role, not hue, so a brand pass can remap them without touching any screen.
/// Values are the "warm study" palette: inkstone black, cream ink, cinnabar, silk gold and jade
/// (docs/VISUAL-DIRECTION.md). Dark is the designed mode. See docs/DESIGN-SYSTEM.md.
@immutable
class DongpoColors extends ThemeExtension<DongpoColors> {
  const DongpoColors({
    required this.page,
    required this.surface,
    required this.surfaceRaised,
    required this.control,
    required this.bar,
    required this.ink,
    required this.inkMuted,
    required this.primary,
    required this.onPrimary,
    required this.primaryText,
    required this.accent,
    required this.success,
    required this.attention,
    required this.highlight,
    required this.divider,
    required this.outline,
  });

  /// Screen background.
  final Color page;

  /// Things that sit on the page: cards, speech bubbles, quiz options, panels.
  final Color surface;

  /// Raised flat panels: Continue reading, the word sheet, Today, the flashcard, dialogs.
  final Color surfaceRaised;

  /// Controls inside a raised panel (quiet buttons, menus, unticked boxes, switch tracks when off).
  final Color control;

  /// The bottom tab bar's background.
  final Color bar;

  /// Body text.
  final Color ink;

  /// Secondary text: English under German, helper lines, the forms line on a word card.
  final Color inkMuted;

  /// The main action (filled buttons, the FAB, the guide's seal) and the ink on it.
  final Color primary, onPrimary;

  /// Text and outlined buttons. Cream ink (the same as [ink]): the app has no red text.
  final Color primaryText;

  /// Silk gold, for quiet emphasis: level tags, progress bars, the Continue reading edge, section
  /// labels, the tab indicator.
  final Color accent;

  /// Jade: right answers, "Saved", read status.
  final Color success;

  /// The edge of a wrong answer. An edge colour only, never text: a cross and the words "Your answer"
  /// carry the meaning, in [inkMuted].
  final Color attention;

  /// Lamp glow (used as a tint): the sentence being read aloud, a tapped word.
  final Color highlight;

  /// Lines that separate content (bubble borders, progress track).
  final Color divider;

  /// Lines that mark a control's edge (cards, quiz options, chips). At least 3:1 against the page.
  final Color outline;

  static const light = DongpoColors(
    page: Color(0xFFF8F3EA),
    surface: Color(0xFFFFFAF2),
    surfaceRaised: Color(0xFFFFFFFF),
    control: Color(0xFFEDE4D4),
    bar: Color(0xFFF1EBDF),
    ink: Color(0xFF241C15),
    inkMuted: Color(0xFF665849),
    primary: Color(0xFFB3301D),
    onPrimary: Color(0xFFFFF6EA),
    primaryText: Color(0xFF241C15),
    accent: Color(0xFF80611A),
    success: Color(0xFF2E7352),
    attention: Color(0xFFB3301D),
    highlight: Color(0xFFF6C24A),
    divider: Color(0xFFE5DCCD),
    outline: Color(0xFF8A7966),
  );

  static const dark = DongpoColors(
    page: Color(0xFF0E0D0C),
    surface: Color(0xFF1A1816),
    surfaceRaised: Color(0xFF232019),
    control: Color(0xFF2C2820),
    bar: Color(0xFF141312),
    ink: Color(0xFFECE7DF),
    inkMuted: Color(0xFFA8A097),
    primary: Color(0xFFB8432E),
    onPrimary: Color(0xFFFBEFE0),
    primaryText: Color(0xFFECE7DF),
    accent: Color(0xFFD4B262),
    success: Color(0xFF86C7A4),
    attention: Color(0xFFB8432E),
    highlight: Color(0xFFE8AC54),
    divider: Color(0xFF2A2724),
    outline: Color(0xFF6F675E),
  );

  @override
  DongpoColors copyWith({
    Color? page,
    Color? surface,
    Color? surfaceRaised,
    Color? control,
    Color? bar,
    Color? ink,
    Color? inkMuted,
    Color? primary,
    Color? onPrimary,
    Color? primaryText,
    Color? accent,
    Color? success,
    Color? attention,
    Color? highlight,
    Color? divider,
    Color? outline,
  }) =>
      DongpoColors(
        page: page ?? this.page,
        surface: surface ?? this.surface,
        surfaceRaised: surfaceRaised ?? this.surfaceRaised,
        control: control ?? this.control,
        bar: bar ?? this.bar,
        ink: ink ?? this.ink,
        inkMuted: inkMuted ?? this.inkMuted,
        primary: primary ?? this.primary,
        onPrimary: onPrimary ?? this.onPrimary,
        primaryText: primaryText ?? this.primaryText,
        accent: accent ?? this.accent,
        success: success ?? this.success,
        attention: attention ?? this.attention,
        highlight: highlight ?? this.highlight,
        divider: divider ?? this.divider,
        outline: outline ?? this.outline,
      );

  @override
  DongpoColors lerp(ThemeExtension<DongpoColors>? other, double t) {
    if (other is! DongpoColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return DongpoColors(
      page: l(page, other.page),
      surface: l(surface, other.surface),
      surfaceRaised: l(surfaceRaised, other.surfaceRaised),
      control: l(control, other.control),
      bar: l(bar, other.bar),
      ink: l(ink, other.ink),
      inkMuted: l(inkMuted, other.inkMuted),
      primary: l(primary, other.primary),
      onPrimary: l(onPrimary, other.onPrimary),
      primaryText: l(primaryText, other.primaryText),
      accent: l(accent, other.accent),
      success: l(success, other.success),
      attention: l(attention, other.attention),
      highlight: l(highlight, other.highlight),
      divider: l(divider, other.divider),
      outline: l(outline, other.outline),
    );
  }
}

/// Gold leaf (9 Dec 2026): the gradient on every gilded accent: the Continue reading edge, the Today and
/// flashcard top edges, progress bars, the guide's avatar ring, section-heading rules, the selected tab
/// marker, switch tracks when on and ticked boxes. Decorative only: it never carries text.
abstract final class Gild {
  static const gradient = LinearGradient(
    begin: Alignment(-1, -.18),
    end: Alignment(1, .18),
    colors: [Color(0xFF9C7A32), Color(0xFFE9CF85), Color(0xFFC29A45), Color(0xFFF2DC9A), Color(0xFFA9873C)],
    stops: [0, .38, .62, .82, 1],
  );

  /// Seal red for the CEFR level stamp (4.0:1 on list rows; large, heavy cut-out letters).
  static const sealRed = Color(0xFFC9503A);
}

/// The gender colours: der blue, die red, das green and plural amber (the usual German teaching
/// colours). They are content, not brand: they carry meaning, so a brand palette never reuses or
/// overrides them. Kept apart from [DongpoColors] for that reason.
@immutable
class GenderColours extends ThemeExtension<GenderColours> {
  const GenderColours({required this.der, required this.die, required this.das, required this.plural});

  final Color der, die, das, plural;

  /// The colour for an article ("der", "die", "das"), or [plural]; null for anything else.
  Color? forArticle(String? art, {bool isPlural = false}) {
    if (art == null) return null;
    if (isPlural) return plural;
    return switch (art) { 'der' => der, 'die' => die, 'das' => das, _ => null };
  }

  static const light = GenderColours(
    der: Color(0xFF2F55B5),
    die: Color(0xFFC0392B),
    das: Color(0xFF1F7A57),
    plural: Color(0xFF9A5B00),
  );

  static const dark = GenderColours(
    der: Color(0xFF86A8FF),
    die: Color(0xFFFF7A66),
    das: Color(0xFF5FD3A4),
    plural: Color(0xFFFFB547),
  );

  @override
  GenderColours copyWith({Color? der, Color? die, Color? das, Color? plural}) => GenderColours(
      der: der ?? this.der, die: die ?? this.die, das: das ?? this.das, plural: plural ?? this.plural);

  @override
  GenderColours lerp(ThemeExtension<GenderColours>? other, double t) {
    if (other is! GenderColours) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return GenderColours(
        der: l(der, other.der), die: l(die, other.die), das: l(das, other.das), plural: l(plural, other.plural));
  }
}
