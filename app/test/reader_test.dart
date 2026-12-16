import 'package:deutsch_reader/core/data/flashcard_store.dart';
import 'package:deutsch_reader/core/data/library_repository.dart';
import 'package:deutsch_reader/core/models/story.dart';
import 'package:deutsch_reader/core/theme/theme.dart';
import 'package:deutsch_reader/features/reader/audio_bar.dart';
import 'package:deutsch_reader/features/reader/reader_screen.dart';
import 'package:deutsch_reader/features/reader/word_sheet.dart';
import 'package:deutsch_reader/services/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'helpers/helpers.dart';

/// A voice that says nothing, so no platform text-to-speech is touched.
class _Silent extends AudioService {
  @override
  Future<SpeakResult> speak(String text, {double speed = 1.0}) async => SpeakResult.completed;

  @override
  Future<void> stop() async {}
}

Finder word(String text) => find.text(text).hitTestable();

Future<FlashcardStore> pumpReader(WidgetTester t, {Map<String, Object> prefs = const {}}) async {
  final cards = FlashcardStore(MemoryFlashcardPersistence());
  await pumpScreen(
    t,
    ReaderScreen(storyId: sampleId, audioController: AudioBarController(service: _Silent())),
    prefs: prefs,
    providers: [
      Provider<LibraryRepository>.value(value: sampleRepo()),
      ChangeNotifierProvider<FlashcardStore>.value(value: cards),
    ],
  );
  return cards;
}

Color? colourOf(WidgetTester t, Finder f) => t.widget<Text>(f).style?.color;

void main() {
  group('reader', () {
    testWidgets('shows the German title, English subtitle and story text', (t) async {
      await pumpReader(t);
      expect(find.text('Brot unter Wasser'), findsOneWidget);
      expect(find.text('Bread under water'), findsOneWidget);
      expect(word('fährt'), findsOneWidget);
      expect(find.textContaining('东坡'), findsNothing);
    });

    testWidgets('nouns take their gender colour; plurals take the plural colour; verbs stay ink', (t) async {
      await pumpReader(t);
      const g = GenderColours.light;
      expect(colourOf(t, word('Bus')), g.der);
      expect(colourOf(t, find.text('U-Boot').first), g.das);
      expect(colourOf(t, word('Meer').first), g.das);
      expect(colourOf(t, find.text('Küche').first), g.die);
      expect(colourOf(t, find.text('Maschinen')), g.plural);
      final ink = colourOf(t, word('fährt'));
      expect(ink, isNot(anyOf(g.der, g.die, g.das, g.plural)));
    });

    testWidgets('with Gender colours off, nouns are ink like every other word', (t) async {
      await pumpReader(t, prefs: {'genderColours': false});
      final ink = colourOf(t, word('fährt'));
      expect(colourOf(t, word('Bus')), ink);
      expect(colourOf(t, find.text('U-Boot').first), ink);
    });

    testWidgets('tapping a verb opens its card and saves a flashcard with the sentence', (t) async {
      final cards = await pumpReader(t);
      await t.tap(word('fährt'));
      await t.pumpAndSettle();
      expect(find.byType(WordCard), findsOneWidget);
      expect(t.widget<Text>(find.byKey(const Key('word-head'))).data, 'fahren');
      expect(t.widget<Text>(find.byKey(const Key('word-forms'))).data, 'fährt · fuhr · ist gefahren');
      expect(find.text('In the story: fährt'), findsOneWidget);
      expect(find.byKey(const ValueKey('cefr-stamp-A1')), findsOneWidget);
      expect(find.byKey(const Key('word-saved')), findsOneWidget);
      expect(find.text('Report a mistake'), findsOneWidget);
      expect(find.textContaining('Ask'), findsNothing);
      final c = cards.card('fahren')!;
      expect(c.deck, FlashDeck.story);
      expect(c.first!.de, 'Heute fährt Tom mit dem Bus nach Laboe.');
      expect(c.first!.form, 'fährt');
    });

    testWidgets('tapping a name says Name and makes no flashcard', (t) async {
      final cards = await pumpReader(t);
      await t.tap(word('Laboe'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('word-labels')), findsOneWidget);
      expect(find.text('Name'), findsOneWidget);
      expect(find.byKey(const Key('word-saved')), findsNothing);
      expect(cards.card('Laboe'), isNull);
    });
  });

  group('word card', () {
    final story = sampleStory();
    Word w(String surface) {
      for (final s in story.paragraphs.expand((p) => p)) {
        for (final tok in s.tokens) {
          if (tok.w == surface) return story.resolve(tok)!;
        }
      }
      throw StateError(surface);
    }

    final sentence = story.paragraphs[0][4];

    Future<void> pumpCard(WidgetTester t, Word word, {bool dark = false}) =>
        pumpScreen(t, Scaffold(body: SingleChildScrollView(child: WordCard(word: word, sentence: sentence))), dark: dark);

    testWidgets('a new noun: article in its gender colour, plural in amber, New word, no stamp', (t) async {
      await pumpCard(t, w('U-Boot'));
      final head = t.widget<Text>(find.byKey(const Key('word-head')));
      expect(head.data, 'das U-Boot');
      expect(head.style?.color, GenderColours.light.das);
      final forms = t.widget<Text>(find.byKey(const Key('word-forms')));
      expect(forms.data, 'die U-Boote');
      expect(forms.style?.color, GenderColours.light.plural);
      expect(find.text('New word'), findsOneWidget);
      expect(find.byKey(const ValueKey('cefr-stamp-A1')), findsNothing);
      expect(find.byKey(const ValueKey('cefr-stamp-A2')), findsNothing);
      expect(find.byKey(const Key('word-in-story')), findsNothing, reason: 'the story used the dictionary form');
      expect(find.text('submarine'), findsOneWidget);
      expect(find.text('Dort steht ein altes U-Boot am Strand.'), findsOneWidget);
      expect(find.text('An old submarine stands on the beach there.'), findsOneWidget);
    });

    testWidgets('a plural form says which form the story used', (t) async {
      await pumpCard(t, w('Männer'));
      expect(t.widget<Text>(find.byKey(const Key('word-head'))).data, 'der Mann');
      expect(t.widget<Text>(find.byKey(const Key('word-head'))).style?.color, GenderColours.light.der);
      expect(find.text('In the story: Männer'), findsOneWidget);
      expect(find.byKey(const ValueKey('cefr-stamp-A1')), findsOneWidget);
    });

    testWidgets('a noun without plural says so; dark theme uses the dark gender colours', (t) async {
      await pumpCard(t, w('Hunger'), dark: true);
      expect(t.widget<Text>(find.byKey(const Key('word-head'))).style?.color, GenderColours.dark.der);
      expect(t.widget<Text>(find.byKey(const Key('word-forms'))).data, 'no plural');
    });

    testWidgets('large text on a small phone: no overflow', (t) async {
      await pumpScreen(t, Scaffold(body: SingleChildScrollView(child: WordCard(word: w('Fischbrötchen'), sentence: sentence))),
          size: phoneSmall, textScale: largeText);
      expectNoOverflow(t);
    });
  });
}
