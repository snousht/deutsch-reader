import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/lexicon.dart';
import 'flashcard_store.dart';

/// The bundled A1 deck (`assets/flashcards/deck-a1.json`): a JSON array of lemma ids, in teaching
/// order. Each id is looked up in the lexicon; ids it doesn't have and names are skipped.
class A1Deck {
  static const asset = 'assets/flashcards/deck-a1.json';

  /// Cards not yet answered, for [FlashcardStore.newCards].
  static List<FlashCard> parse(String json, Lexicon lexicon) {
    final ids = jsonDecode(json);
    if (ids is! List) return const [];
    final seen = <String>{};
    return [
      for (final id in ids)
        if (id is String && seen.add(id))
          if (lexicon[id] case final l? when !l.isName) FlashCard.of(l, FlashDeck.a1)
    ];
  }

  /// Loads the deck; an unreadable asset gives an empty deck.
  static Future<List<FlashCard>> load({AssetBundle? bundle, Lexicon? lexicon}) async {
    try {
      final lex = lexicon ?? await Lexicon.load(bundle);
      return parse(await (bundle ?? rootBundle).loadString(asset), lex);
    } catch (_) {
      return const [];
    }
  }
}
