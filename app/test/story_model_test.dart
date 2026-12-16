import 'dart:convert';

import 'package:deutsch_reader/core/data/a1_deck.dart';
import 'package:deutsch_reader/core/models/lexicon.dart';
import 'package:deutsch_reader/core/models/story.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/helpers.dart';

void main() {
  group('sample story (assets/library/brot-unter-wasser.json)', () {
    final story = sampleStory();

    test('22 sentences in 4 paragraphs, each sentence equal to its tokens joined', () {
      expect(story.paragraphs, hasLength(4));
      expect(story.paragraphs.expand((p) => p), hasLength(22));
      for (final s in story.paragraphs.expand((p) => p)) {
        expect(s.tokens.map((t) => t.w).join(), s.de);
        expect(s.en, isNotEmpty);
        expect(s.en.contains('—'), isFalse, reason: 'no em dashes');
      }
      expect(story.title, 'Brot unter Wasser');
      expect(cefrLabel(story.level), 'A2');
    });

    test('every word token links to a lemma that exists', () {
      for (final s in story.paragraphs.expand((p) => p)) {
        for (final t in s.tokens) {
          if (t.l == null) continue;
          expect(story.lemma(t.l!), isNotNull, reason: '"${t.w}" links to missing lemma "${t.l}"');
        }
      }
    });

    test('three quiz questions, three options each, answer in range', () {
      expect(story.quiz, hasLength(3));
      for (final q in story.quiz) {
        expect(q.options, hasLength(3));
        expect(q.answer, inInclusiveRange(0, 2));
        expect(q.en, isNotEmpty);
      }
    });

    test('names and new words come from the story’s own lex', () {
      expect(story.lemma('Tom')!.isName, isTrue);
      expect(story.lemma('U-Boot')!.isNew, isTrue);
      expect(story.newWords, containsAll(['U-Boot', 'Fischbrötchen']));
      expect(story.vocabularyIds, isNot(contains('Tom')), reason: 'names never make cards');
      expect(story.vocabularyIds, contains('fahren'));
    });

    test('the recording matches the sentences', () {
      final a = story.audio!;
      expect(a.url, 'assets/audio/$sampleId.mp3');
      expect(a.timings, hasLength(22));
      expect(a.voice, startsWith('de-DE-'));
    });
  });

  group('resolving words', () {
    final story = sampleStory();
    Word? find(String surface) {
      for (final s in story.paragraphs.expand((p) => p)) {
        for (final t in s.tokens) {
          if (t.w == surface) return story.resolve(t);
        }
      }
      return null;
    }

    test('a verb form resolves to its infinitive with the forms line', () {
      final w = find('fährt')!;
      expect(w.id, 'fahren');
      expect(w.lemma.display, 'fahren');
      expect(w.lemma.subline, 'fährt · fuhr · ist gefahren');
      expect(w.differsFromHead, isTrue);
      expect(w.lemma.gender, isNull);
    });

    test('a noun shows its article, plural and gender', () {
      final w = find('Meer')!;
      expect(w.lemma.display, 'das Meer');
      expect(w.lemma.subline, 'die Meere');
      expect(w.lemma.gender, Gender.das);
      expect(w.plural, isFalse);
      expect(w.differsFromHead, isFalse);
    });

    test('plural nouns are marked plural', () {
      expect(find('Maschinen')!.plural, isTrue);
      expect(find('Männer')!.plural, isTrue);
      expect(find('Küche')!.plural, isFalse);
    });

    test('a context gloss wins over the lemma gloss', () {
      final w = find('zum')!;
      expect(w.gloss, contains('zum ersten Mal'));
    });

    test('spaces and punctuation are not words', () {
      expect(story.resolve(const Token(w: ' ')), isNull);
      expect(story.resolve(const Token(w: '.')), isNull);
      expect(story.resolve(const Token(w: '„')), isNull);
    });

    test('a token without a lemma id is looked up through the forms table', () {
      final w = story.resolve(const Token(w: 'fährt'))!;
      expect(w.id, 'fahren');
      expect(story.resolve(const Token(w: 'Heute'))!.id, 'heute', reason: 'lower case at the start of a sentence');
      expect(story.resolve(const Token(w: 'Xylofon')), isNull);
    });

    test('quiz questions resolve their words', () {
      final q = story.quiz.first;
      final words = [for (final t in q.tokens) story.resolve(t)].whereType<Word>().map((w) => w.id);
      expect(words, containsAll(['kommen', 'Tom']));
    });
  });

  group('lexicon format', () {
    test('reads lemmas and forms, and skips malformed entries', () {
      final lex = Lexicon.fromJson(jsonDecode('''
        {"version": 1, "sources": ["test"],
         "lemmas": {
           "Bus": {"head": "Bus", "art": "der", "pos": "noun", "plural": "Busse", "forms": null, "gloss": "bus", "cefr": "A1"},
           "Hunger": {"head": "Hunger", "art": "der", "pos": "noun", "plural": "no plural", "gloss": "hunger", "cefr": "A1"},
           "kaputt": {"head": "kaputt"},
           "x": {"head": "x", "art": "le", "pos": "noun", "gloss": "bad article", "cefr": "B1"}
         },
         "forms": {"Busse": ["Bus"], "bad": "Bus"}}
      ''') as Map<String, dynamic>);
      expect(lex.version, 1);
      expect(lex['Bus']!.display, 'der Bus');
      expect(lex['Bus']!.subline, 'die Busse');
      expect(lex['Hunger']!.subline, 'no plural');
      expect(lex['Hunger']!.hasPlural, isFalse);
      expect(lex['kaputt'], isNull, reason: 'no gloss');
      expect(lex['x']!.art, isNull, reason: 'only der, die and das');
      expect(lex['x']!.cefr, isNull, reason: 'only A1 and A2');
      expect(lex.lemmasFor('Busse'), ['Bus']);
      expect(lex.forms.containsKey('bad'), isFalse);
    });

    test('the bundled lexicon reads, with gender on every noun', () {
      final lex = sampleLexicon();
      expect(lex.lemmas.length, greaterThan(50));
      expect(lex['fahren']!.forms, 'fährt · fuhr · ist gefahren');
      expect(lex['Leute']!.pluralOnly, isTrue, reason: 'die Leute is plural, coloured as a plural');
      expect(lex['Frau']!.pluralOnly, isFalse);
      for (final l in lex.lemmas.values) {
        if (l.pos == 'noun') expect(l.art, isNotNull, reason: '${l.id} has no article');
      }
    });
  });

  group('A1 deck', () {
    test('the bundled deck’s ids are all in the lexicon, with no names', () {
      final lex = sampleLexicon();
      final ids = (jsonDecode(readAsset(A1Deck.asset)) as List).cast<String>();
      final cards = A1Deck.parse(readAsset(A1Deck.asset), lex);
      expect(cards, hasLength(ids.length));
      expect(cards.first.shown, isNotEmpty);
    });

    test('skips unknown ids, repeats and names', () {
      final lex = Lexicon(lemmas: {
        'Brot': const Lemma(id: 'Brot', head: 'Brot', art: 'das', pos: 'noun', plural: 'Brote', gloss: 'bread', cefr: 'A1'),
        'Anna': const Lemma(id: 'Anna', head: 'Anna', pos: 'name', gloss: 'Anna'),
      });
      final cards = A1Deck.parse('["Brot", "Brot", "Anna", "nope"]', lex);
      expect(cards.map((c) => c.word), ['Brot']);
      expect(cards.single.shown, 'das Brot');
      expect(cards.single.art, 'das');
      expect(cards.single.sub, 'die Brote');
      expect(A1Deck.parse('{}', lex), isEmpty);
    });
  });

  test('tokenize splits words, spaces and punctuation, and links what it can', () {
    final lex = sampleLexicon();
    final t = tokenize('Tom fährt.', lex);
    expect(t.map((x) => x.w), ['Tom', ' ', 'fährt', '.']);
    expect(t[2].l, 'fahren');
  });
}
