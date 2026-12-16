// Tapping that works below the fold. See docs/TESTING.md.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Brings [finder]'s first match on screen, taps it, then settles.
///
/// - Already hit-testable: just taps.
/// - Built but off screen (in a Column inside a scroll view): ensureVisible first.
/// - Not built yet (a lazy ListView item further down): scrolls [scrollable] (default: the first
///   Scrollable) by [delta] until it appears.
///
/// Set [settle] to false when the tap starts an endless animation.
Future<void> tapVisible(
  WidgetTester tester,
  Finder finder, {
  Finder? scrollable,
  double delta = 200,
  bool settle = true,
}) async {
  if (finder.hitTestable().evaluate().isEmpty) {
    if (finder.evaluate().isNotEmpty) {
      await tester.ensureVisible(finder.first);
      await tester.pumpAndSettle();
    } else {
      // Pass the finder itself: finder.first throws while nothing is built yet.
      await tester.scrollUntilVisible(finder, delta, scrollable: scrollable ?? find.byType(Scrollable).first);
      // scrollUntilVisible ends with a jump but no layout; settle so hit-testing sees the new position.
      await tester.pumpAndSettle();
    }
  }
  final target = finder.hitTestable();
  if (target.evaluate().isEmpty) {
    fail('tapVisible: $finder is on screen but covered (by a sheet, bar or dialog?)');
  }
  await tester.tap(target.first);
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}
