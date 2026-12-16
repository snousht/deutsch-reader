import 'package:material_ui/material_ui.dart';

// Spacing, radii, sizes and motion. They are compile-time constants (not ThemeExtensions) so widgets
// can stay const; a brand pass still changes them here, in core/theme, and nowhere else.

/// Spacing on a 4 dp grid. `x2` = 2 × 4 = 8 dp. Half steps exist because the current layout uses them.
abstract final class Space {
  static const double x0_25 = 1;
  static const double x0_5 = 2;
  static const double x1 = 4;
  static const double x1_5 = 6;
  static const double x2 = 8;
  static const double x2_5 = 10;
  static const double x3 = 12;
  static const double x3_5 = 14;
  static const double x4 = 16;
  static const double x5 = 20;
  static const double x6 = 24;
  static const double x7 = 28;
  static const double x8 = 32;

  /// Padding either side of a tappable word, so a tapped word's glow doesn't touch its neighbours.
  static const double wordGap = 0.5;

  /// The space between words in story text (about one space at the standard reader size).
  static const double wordSpace = 4;

  /// Bottom padding so the last item scrolls clear of a floating button or a bottom bar.
  static const double clearFab = 96;
  static const double clearAudioBar = 120;
  static const double clearBottomButton = 140;
}

/// Corner radii. Square corners everywhere (Conor, 9 Dec 2026): panels, buttons, the FAB, sheets, menus,
/// switches, tick boxes and calendar cells. Only round things stay round: the guide avatar and the play
/// button ([round]). The names stay so a later pass can bring a radius back in one place.
abstract final class Radii {
  static const double hairline = 0;
  static const double xs = 0;
  static const double sm = 0;
  static const double md = 0;
  static const double lg = 0;

  /// The flashcard.
  static const double card = 0;

  /// Top corners of a bottom sheet.
  static const double sheet = 0;

  /// The floating action button.
  static const double fab = 0;

  /// Formerly fully rounded ends (pills); square now.
  static const double pill = 0;

  /// A true circle: the play button.
  static const double round = 999;

  /// The guide seal's corner, as a fraction of its width.
  static const double sealFactor = .18;
}

/// Fixed sizes.
abstract final class Sizes {
  /// Minimum touch target (Material and WCAG guidance).
  static const double touchTarget = 48;

  /// Full-width primary buttons.
  static const double buttonTall = 52;

  /// A quiz option's minimum height.
  static const double option = 56;

  /// The audio bar's height.
  static const double audioBar = 52;

  static const double iconSm = 16;
  static const double iconMd = 18;

  static const double spinnerSm = 16;
  static const double spinnerMd = 18;
  static const double spinnerStroke = 2;

  static const double progressThin = 4;
  static const double progressThick = 6;

  /// The guide avatar's gold ring.
  static const double avatarRing = 2;

  /// The gold-leaf left edge on Continue reading.
  static const double gildEdge = 4;

  /// The gold-leaf top edge on the Today panel and the flashcard.
  static const double gildTop = 3;

  /// A gilded progress bar.
  static const double gildBar = 3;

  /// The cinnabar left edge on a wrong quiz answer.
  static const double wrongEdge = 4;

  /// The CEFR stamp's height.
  static const double stampHeight = 52;

  /// The CEFR stamp on a library card.
  static const double stampSmall = 44;

  /// The underline under a tapped word in the reader.
  static const double wordUnderline = 2;

  /// The edge of a quiz option.
  static const double optionEdge = 1.5;

  /// A story circle in the Progress week panel.
  static const double goalDot = 30;

  /// The bottom tab bar's height.
  static const double tabBar = 64;

  /// Content never grows wider than this on a tablet.
  static const double maxContent = 640;
}

/// The guide's sizes, smallest to largest. The avatar image is readable at the smallest.
abstract final class AvatarSize {
  static const double inline = 44; // library and New story greetings
  static const double small = 48; // end of story
  static const double medium = 56; // quiz result
  static const double large = 72; // waiting and error screens
  static const double hero = 88; // the largest circle

  /// The onboarding portrait's height; its width follows the painting (3:4).
  static const double portrait = 220;
  static const double portraitAspect = 3 / 4;

  /// The seal glyph is half the seal's width.
  static const double glyphFactor = .5;
}

/// Durations and curves. Screens should respect reduced motion (MediaQuery.disableAnimationsOf).
abstract final class Motion {
  /// Small reveals, such as a sentence's English opening.
  static const Duration quick = Duration(milliseconds: 180);

  /// Swapping one view for another (quiz question to result).
  static const Duration standard = Duration(milliseconds: 200);

  /// Jade ink spreading from the tap point on a right quiz answer: the app's one animation.
  static const Duration inkSpread = Duration(milliseconds: 600);
  static const Curve inkSpreadCurve = Curves.easeOut;

  /// Scrolling to follow read-aloud.
  static const Duration scroll = Duration(milliseconds: 350);

  static const Curve ease = Curves.easeOutCubic;

  /// [d], or no animation at all when the system asks for reduced motion.
  static Duration of(BuildContext context, Duration d) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : d;

  /// True when the system asks for reduced motion: jump instead of scrolling, hold the guide still.
  static bool reduced(BuildContext context) => MediaQuery.disableAnimationsOf(context);
}

/// Depth. Cards are flat with an outline. Only the guide (seal or avatar), the FAB, sheets and menus cast a
/// shadow.
abstract final class Elevation {
  static const double card = 0;
  static const double sealShadowBlur = 8;
  static const Offset sealShadowOffset = Offset(0, 3);
  static const double sealShadowAlpha = .25;
}

/// Opacities used to tint a surface with a role colour.
abstract final class Tint {
  // Kept low so the weakest tone colour still reads at AA on the tinted surface.
  static const double successFill = .12;

  /// A wrong answer gets an edge and a cross, no fill.
  static const double attentionFill = 0;
  static const double readAloud = .14;
  static const double selectedWord = .14;

  /// Section-heading rules: gold leaf at this strength.
  static const double headingRule = .45;

  /// The jade ink circle on a right answer.
  static const double inkSpread = .28;

  /// The selected tab, segment or day: accent at this strength.
  static const double selected = .22;

  /// A day read on the Progress calendar: accent at this strength.
  static const double dayRead = .7;
  static const double disabled = .5;
}
