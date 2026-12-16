import 'package:deutsch_reader/core/data/flashcard_store.dart';
import 'package:deutsch_reader/core/data/library_repository.dart';
import 'package:deutsch_reader/features/library/library_screen.dart';
import 'package:deutsch_reader/features/settings/credits_screen.dart';
import 'package:deutsch_reader/features/settings/settings_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'helpers/helpers.dart';

/// Any Han character: the German app shows none.
final han = RegExp(r'[㐀-鿿]');

void expectNoChinese(WidgetTester t) {
  for (final w in t.widgetList<Text>(find.byType(Text))) {
    final s = w.data ?? w.textSpan?.toPlainText() ?? '';
    expect(han.hasMatch(s), isFalse, reason: 'Chinese text on screen: $s');
  }
}

void main() {
  setUp(() => rootBundle.clear());

  group('library', () {
    Future<void> pumpLibrary(WidgetTester t, {Size size = phoneTall, double textScale = 1}) => pumpScreen(
          t,
          const LibraryScreen(),
          size: size,
          textScale: textScale,
          prefs: {'onboarded': true},
          providers: [
            Provider<LibraryRepository>.value(value: sampleRepo()),
            ChangeNotifierProvider<FlashcardStore>.value(value: FlashcardStore(MemoryFlashcardPersistence())),
          ],
        );

    testWidgets('lists the bundled story with its English title and level stamp', (t) async {
      await pumpLibrary(t);
      expect(find.text('Deutsch'), findsOneWidget);
      expect(find.text('Brot unter Wasser'), findsOneWidget);
      expect(find.textContaining('Bread under water'), findsWidgets);
      expect(find.byKey(const ValueKey('cefr-stamp-A2')), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing, reason: 'no story generation');
      expectNoChinese(t);
    });

    testWidgets('large text on a small phone: no overflow', (t) async {
      await pumpLibrary(t, size: phoneSmall, textScale: largeText);
      expectNoOverflow(t);
    });
  });

  group('settings', () {
    testWidgets('Gender colours is on by default and switches off', (t) async {
      final learner = await pumpScreen(t, const SettingsScreen());
      expect(find.text('Gender colours'), findsOneWidget);
      expect(learner.genderColours, isTrue);
      await tapVisible(t, find.byKey(const Key('gender-colours')));
      expect(learner.genderColours, isFalse);
      await tapVisible(t, find.byKey(const Key('gender-colours')));
      expect(learner.genderColours, isTrue);
    });

    testWidgets('levels are A1 and A2; no pinyin, script or tone settings', (t) async {
      final learner = await pumpScreen(t, const SettingsScreen());
      await tapVisible(t, find.byKey(const ValueKey('level-2')));
      expect(learner.level, 2);
      for (final gone in ['Pinyin', 'Tone colours', 'Traditional', 'Characters', 'Server']) {
        expect(find.textContaining(gone), findsNothing, reason: '$gone is a Chinese-only setting');
      }
      expectNoChinese(t);
    });

    testWidgets('large text on a small phone: no overflow', (t) async {
      await pumpScreen(t, const SettingsScreen(), size: phoneSmall, textScale: largeText);
      expectNoOverflow(t);
    });

    testWidgets('credits carry the word data attribution', (t) async {
      await pumpScreen(t, const CreditsScreen());
      expect(find.textContaining('Wiktionary contributors, CC BY-SA 4.0'), findsOneWidget);
      expect(find.textContaining('Goethe-Institut'), findsWidgets);
    });
  });
}
