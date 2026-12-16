import 'package:material_ui/material_ui.dart';

import 'colors.dart';
import 'metrics.dart';
import 'type.dart';

export 'colors.dart';
export 'metrics.dart';
export 'type.dart';

/// Builds the app's ThemeData from the tokens. A brand pass changes colors.dart, type.dart,
/// metrics.dart and this file only (see docs/DESIGN-SYSTEM.md).
class DongpoTheme {
  static ThemeData light() => _build(Brightness.light, DongpoColors.light, GenderColours.light);

  static ThemeData dark() => _build(Brightness.dark, DongpoColors.dark, GenderColours.dark);

  static ThemeData _build(Brightness b, DongpoColors c, GenderColours genders) {
    final scheme = ColorScheme.fromSeed(seedColor: c.primary, brightness: b).copyWith(
      primary: c.primary,
      onPrimary: c.onPrimary,
      secondary: c.accent,
      surface: c.surface,
      onSurface: c.ink,
      onSurfaceVariant: c.inkMuted,
      // Every surface comes from a role, so Material's seed colour never tints a card or a sheet.
      surfaceDim: c.page,
      surfaceBright: c.surfaceRaised,
      surfaceContainerLowest: c.page,
      surfaceContainerLow: c.surface,
      surfaceContainer: c.surface,
      surfaceContainerHigh: c.surfaceRaised,
      surfaceContainerHighest: c.surfaceRaised,
      surfaceTint: Colors.transparent,
      // Control edges (outlined buttons, chips, segmented buttons, text fields) need 3:1.
      outline: c.outline,
      outlineVariant: c.outline,
    );
    final text = _textTheme(b, c);
    // Square corners everywhere (9 Dec 2026); only the guide's avatar and the play button are round.
    const square = RoundedRectangleBorder();
    final buttonLabel = text.labelLarge;
    bool on(Set<WidgetState> s) => s.contains(WidgetState.selected);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: c.page,
      canvasColor: c.page,
      // Source Sans 3 for UI and story text.
      fontFamily: BrandFonts.ui,
      textTheme: text,
      appBarTheme: AppBarThemeData(
        backgroundColor: c.page,
        foregroundColor: c.ink,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        titleTextStyle: text.titleLarge,
        actionsIconTheme: IconThemeData(color: c.inkMuted),
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        surfaceTintColor: Colors.transparent,
        elevation: Elevation.card,
        // Flat colour panels, no outlines: panels are told apart by small gaps.
        shape: square,
        margin: const EdgeInsets.symmetric(vertical: Space.x0_5 + Space.x0_25),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surfaceRaised,
        modalBackgroundColor: c.surfaceRaised,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: c.control,
        dragHandleSize: const Size(36, 4),
        shape: square,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: c.control,
        surfaceTintColor: Colors.transparent,
        shape: square,
        textStyle: text.bodyLarge,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surfaceRaised,
        surfaceTintColor: Colors.transparent,
        shape: square,
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyLarge,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: c.control,
        shape: square,
        contentTextStyle: text.bodyLarge,
        actionTextColor: c.accent,
      ),
      // Buttons are square. Text and outlined buttons are cream ink: the app has no red text. The quiet
      // (outlined) button is a flat control-coloured panel with no outline.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.primary,
          foregroundColor: c.onPrimary,
          shape: square,
          textStyle: buttonLabel,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: c.primary,
          foregroundColor: c.onPrimary,
          elevation: 0,
          shape: square,
          textStyle: buttonLabel,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(foregroundColor: c.primaryText, shape: square, textStyle: buttonLabel)),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.primaryText,
          backgroundColor: c.control,
          side: BorderSide.none,
          shape: square,
          textStyle: buttonLabel,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: c.primary,
        foregroundColor: c.onPrimary,
        shape: square,
        extendedTextStyle: buttonLabel,
      ),
      iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: c.inkMuted)),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: c.accent,
        linearTrackColor: c.control,
        circularTrackColor: Colors.transparent,
      ),
      // Settings uses the square GildedSwitch (features/common/gild.dart); this styles any stock Switch.
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith((s) => on(s) ? c.accent : c.control),
        thumbColor: WidgetStateProperty.resolveWith((s) => on(s) ? c.page : c.inkMuted),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      // Square tick boxes, gold when ticked (GildedTick draws the gold-leaf version).
      checkboxTheme: CheckboxThemeData(
        shape: square,
        side: BorderSide(color: c.inkMuted, width: Sizes.optionEdge),
        fillColor: WidgetStateProperty.resolveWith((s) => on(s) ? c.accent : c.control),
        checkColor: WidgetStatePropertyAll(c.page),
      ),
      chipTheme: ChipThemeData(
        shape: square,
        side: BorderSide.none,
        backgroundColor: c.surface,
        selectedColor: c.control,
        showCheckmark: false,
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: c.accent,
        thumbColor: c.accent,
        inactiveTrackColor: c.divider,
        valueIndicatorColor: c.surfaceRaised,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((s) => on(s) ? c.control : c.surface),
          foregroundColor: WidgetStateProperty.resolveWith((s) => on(s) ? c.ink : c.inkMuted),
          side: const WidgetStatePropertyAll(BorderSide.none),
          shape: const WidgetStatePropertyAll(square),
          textStyle: WidgetStatePropertyAll(text.bodyLarge),
        ),
      ),
      // A stock NavigationBar, if one is ever used; the app's own tab bar draws a gold-leaf marker.
      navigationBarTheme: NavigationBarThemeData(
        height: Sizes.tabBar,
        backgroundColor: c.bar,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: Colors.transparent,
        indicatorShape: square,
        iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(color: on(s) ? c.ink : c.inkMuted)),
        labelTextStyle: WidgetStateProperty.resolveWith((s) => on(s)
            ? text.labelMedium?.copyWith(color: c.ink, fontWeight: FontWeight.w600)
            : text.labelMedium?.copyWith(color: c.inkMuted)),
      ),
      listTileTheme: ListTileThemeData(
        shape: square,
        iconColor: c.inkMuted,
        textColor: c.ink,
        subtitleTextStyle: text.bodyMedium?.copyWith(color: c.inkMuted),
      ),
      dividerTheme: DividerThemeData(color: c.divider, space: 1, thickness: 1),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadePageTransitionsBuilder(),
        TargetPlatform.iOS: FadePageTransitionsBuilder(),
      }),
      extensions: [c, genders, DongpoType.standard],
    );
  }

  /// Latin text: Source Sans 3 throughout, Fraunces Light (300) for titles and the quiz score (displayMedium).
  /// Sizes from docs/VISUAL-DIRECTION.md §4.
  static TextTheme _textTheme(Brightness b, DongpoColors c) {
    final typography = Typography.material2021();
    final base = (b == Brightness.dark ? typography.white : typography.black)
        .apply(fontFamily: BrandFonts.ui, bodyColor: c.ink, displayColor: c.ink);
    TextStyle? display(TextStyle? s, double size, [double? height]) =>
        s?.copyWith(fontFamily: BrandFonts.display, fontWeight: FontWeight.w300, fontSize: size, height: height);
    return base.copyWith(
      displayMedium: display(base.displayMedium, 56, 1),
      headlineSmall: display(base.headlineSmall, 24),
      titleLarge: display(base.titleLarge, 20),
      titleMedium: display(base.titleMedium, 18),
      // Settings section labels: Source Sans 3, 15/600, in accent at the use.
      titleSmall: base.titleSmall?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
      bodyLarge: base.bodyLarge?.copyWith(fontSize: 16),
      bodyMedium: base.bodyMedium?.copyWith(fontSize: 14),
      bodySmall: base.bodySmall?.copyWith(fontSize: 13),
      labelLarge: base.labelLarge?.copyWith(fontSize: 16, fontWeight: FontWeight.w600),
      labelMedium: base.labelMedium?.copyWith(fontSize: 13),
    );
  }

  /// [base] with the reader's story text at text size [step]. Wrap story text only.
  static ThemeData withReaderSize(ThemeData base, int step) {
    final type = base.extension<DongpoType>() ?? DongpoType.standard;
    return base.copyWith(extensions: [
      for (final e in base.extensions.values)
        if (e is! DongpoType) e,
      type.forReaderSize(step),
    ]);
  }
}

/// A plain fade between screens ([Motion.standard]). Under reduced motion the new screen appears at once.
class FadePageTransitionsBuilder extends PageTransitionsBuilder {
  const FadePageTransitionsBuilder();

  @override
  Duration get transitionDuration => Motion.standard;

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation, Widget child) {
    if (Motion.reduced(context)) return child;
    return FadeTransition(opacity: CurvedAnimation(parent: animation, curve: Motion.ease), child: child);
  }
}

/// Token accessors. Each falls back to the standard tokens for the current brightness, so a widget
/// shown under a plain ThemeData (a test, a dialog with its own theme) still draws.
extension DongpoThemeX on BuildContext {
  bool get _dark => Theme.of(this).brightness == Brightness.dark;

  /// Colour roles.
  DongpoColors get dc =>
      Theme.of(this).extension<DongpoColors>() ?? (_dark ? DongpoColors.dark : DongpoColors.light);

  /// The protected gender colours.
  GenderColours get genders => Theme.of(this).extension<GenderColours>() ?? (_dark ? GenderColours.dark : GenderColours.light);

  /// Story text and app-specific type styles.
  DongpoType get type => Theme.of(this).extension<DongpoType>() ?? DongpoType.standard;
}
