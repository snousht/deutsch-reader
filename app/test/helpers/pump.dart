// Shared set-up for widget tests. See docs/TESTING.md.
import 'package:deutsch_reader/core/data/learner_store.dart';
import 'package:deutsch_reader/core/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Phone sizes in logical pixels. The default test surface (800x600) is wider than any phone and
/// shorter than most, so buttons that fit in a test can overflow or sit below the fold on a phone.
const phoneSmall = Size(360, 640);
const phoneTall = Size(412, 915);

/// The largest text size to check layouts at (Android's largest font plus the app's XL setting
/// land around here).
const largeText = 2.0;

/// Pumps [home] inside a MaterialApp with the app theme, a fresh [LearnerStore] built from
/// [prefs], a phone-sized surface and the given text scale. Returns the learner store.
///
/// [providers] are added after the learner store (for example a fake LibraryRepository or a
/// FlashcardStore). Set [settle] to false for screens with endless animations (a spinner), where
/// pumpAndSettle would time out.
Future<LearnerStore> pumpScreen(
  WidgetTester tester,
  Widget home, {
  Map<String, Object> prefs = const {},
  double textScale = 1.0,
  Size size = phoneTall,
  bool dark = false,
  List<SingleChildWidget> providers = const [],
  bool settle = true,
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final learner = await LearnerStore.load();
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MultiProvider(
    providers: [ChangeNotifierProvider.value(value: learner), ...providers],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: dark ? DongpoTheme.dark() : DongpoTheme.light(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: home,
    ),
  ));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  return learner;
}

/// Fails if a layout error (usually "A RenderFlex overflowed by N pixels") happened since the last
/// check. Call it after pumping a screen at [largeText] on [phoneSmall].
void expectNoOverflow(WidgetTester tester) {
  final error = tester.takeException();
  expect(error, isNull, reason: 'Layout error, often an overflow at large text or on a small phone: $error');
}
