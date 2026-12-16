import 'package:deutsch_reader/core/data/a1_deck.dart';
import 'package:deutsch_reader/core/data/flashcard_store.dart';
import 'package:deutsch_reader/core/models/lexicon.dart';
import 'package:deutsch_reader/core/theme/theme.dart';
import 'package:deutsch_reader/features/flashcards/flashcard_session_screen.dart';
import 'package:deutsch_reader/features/flashcards/flashcards_home_screen.dart';
import 'package:deutsch_reader/services/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'helpers/helpers.dart';

class _Silent extends AudioService {
  @override
  Future<SpeakResult> speak(String text, {double speed = 1.0}) async => SpeakResult.completed;

  @override
  Future<void> stop() async {}
}

final morning = DateTime(2026, 12, 16, 9);

const boot = Lemma(id: 'U-Boot', head: 'U-Boot', art: 'das', pos: 'noun', plural: 'U-Boote', gloss: 'submarine', kind: 'new');
const fahren = Lemma(
    id: 'fahren', head: 'fahren', pos: 'verb', forms: 'fährt · fuhr · ist gefahren', gloss: 'to go', cefr: 'A1');
const tom = Lemma(id: 'Tom', head: 'Tom', pos: 'name', gloss: 'Tom, a name', kind: 'name');

const ref = SentenceRef(
    storyId: 's', paragraph: 0, sentence: 3, de: 'Heute fährt Tom mit dem Bus nach Laboe.', en: 'Today Tom takes the bus.', form: 'fährt');

void main() {
  group('store', () {
    test('a tapped word makes a Story words card with its head, article and forms; names make none', () async {
      final store = FlashcardStore(MemoryFlashcardPersistence());
      await store.recordTap(boot, sentence: ref);
      await store.recordTap(fahren, sentence: ref);
      await store.recordTap(tom, sentence: ref);
      final b = store.card('U-Boot')!;
      expect(b.deck, FlashDeck.story);
      expect(b.shown, 'das U-Boot');
      expect(b.art, 'das');
      expect(b.sub, 'die U-Boote');
      final f = store.card('fahren')!;
      expect(f.shown, 'fahren');
      expect(f.sub, 'fährt · fuhr · ist gefahren');
      expect(f.first!.form, 'fährt');
      expect(store.card('Tom'), isNull);
    });

    test('cards, answers and sentences survive a reload', () async {
      final disk = MemoryFlashcardPersistence();
      final a = FlashcardStore(disk);
      await a.recordTap(boot, sentence: ref);
      await a.review(a.card('U-Boot')!, FlashRating.good, now: morning);
      final b = FlashcardStore(disk);
      await b.load();
      final c = b.card('U-Boot')!;
      expect(c.shown, 'das U-Boot');
      expect(c.art, 'das');
      expect(c.first!.de, ref.de);
      expect(c.isNew, isFalse);
    });

    test('again comes back sooner than good, good sooner than easy', () async {
      final store = FlashcardStore(MemoryFlashcardPersistence());
      final cards = A1Deck.parse('["fahren", "U-Boot", "Brot"]', Lexicon(lemmas: {
        'fahren': fahren,
        'U-Boot': const Lemma(id: 'U-Boot', head: 'U-Boot', art: 'das', pos: 'noun', gloss: 'submarine', cefr: 'A2'),
        'Brot': const Lemma(id: 'Brot', head: 'Brot', art: 'das', pos: 'noun', gloss: 'bread', cefr: 'A1'),
      }));
      final again = await store.review(cards[0], FlashRating.again, now: morning);
      final good = await store.review(cards[1], FlashRating.good, now: morning);
      final easy = await store.review(cards[2], FlashRating.easy, now: morning);
      expect(again.due!.isBefore(good.due!), isTrue);
      expect(good.due!.isBefore(easy.due!), isTrue);
      expect(again.deck, FlashDeck.a1);
    });
  });

  group('screens', () {
    final deck = A1Deck.parse(readAsset(A1Deck.asset), sampleLexicon());

    testWidgets('home lists the A1 and Story words decks', (t) async {
      final store = FlashcardStore(MemoryFlashcardPersistence());
      await pumpScreen(
        t,
        FlashcardsHomeScreen(loadDeck: () async => deck, clock: () => morning),
        providers: [ChangeNotifierProvider<FlashcardStore>.value(value: store)],
      );
      expect(find.text('Flashcards'), findsOneWidget);
      expect(find.text('0 of ${deck.length} started'), findsOneWidget);
      expect(find.text('Words you tapped while reading'), findsOneWidget);
      expect(find.byKey(const ValueKey('cefr-stamp-A1')), findsWidgets);
      expect(find.textContaining('HSK'), findsNothing);
      expect(find.byKey(const Key('start')), findsOneWidget);
    });

    testWidgets('home at large text on a small phone: no overflow', (t) async {
      final store = FlashcardStore(MemoryFlashcardPersistence());
      await pumpScreen(
        t,
        FlashcardsHomeScreen(loadDeck: () async => deck, clock: () => morning),
        providers: [ChangeNotifierProvider<FlashcardStore>.value(value: store)],
        size: phoneSmall,
        textScale: largeText,
      );
      expectNoOverflow(t);
    });

    testWidgets('a noun card shows its article in the gender colour, then the meaning', (t) async {
      final store = FlashcardStore(MemoryFlashcardPersistence());
      await store.recordTap(boot, sentence: ref);
      await pumpScreen(
        t,
        FlashcardSessionScreen(cards: [store.card('U-Boot')!], clock: () => morning, audio: _Silent()),
        providers: [ChangeNotifierProvider<FlashcardStore>.value(value: store)],
      );
      final head = find.text('das U-Boot');
      expect(head, findsOneWidget);
      expect(t.widget<Text>(head).style?.color, GenderColours.light.das);
      await t.tap(find.byKey(const Key('show-answer')));
      await t.pumpAndSettle();
      expect(find.text('submarine'), findsOneWidget);
      expect(t.widget<Text>(find.byKey(const Key('card-forms'))).data, 'die U-Boote');
      await t.tap(find.byKey(const Key('rate-good')));
      await t.pumpAndSettle();
      expect(store.card('U-Boot')!.isNew, isFalse);
    });
  });
}
