import 'dart:convert';

import 'package:flutter/services.dart';

/// Grammatical gender of a noun, from its article. Plural nouns are shown apart (amber).
enum Gender { der, die, das }

/// One dictionary word (docs/STORY-FORMAT.md, "Lexicon"). The app's lexicon is
/// `assets/lexicon/lexicon.json`; a story can add its own words (new words, names) in its `lex`.
class Lemma {
  const Lemma({
    required this.id,
    required this.head,
    required this.pos,
    required this.gloss,
    this.art,
    this.plural,
    this.forms,
    this.cefr,
    this.kind = 'word',
  });

  /// The key stories link to, for example "fahren" or "U-Boot".
  final String id;

  /// The dictionary form without its article: "U-Boot", "fahren".
  final String head;

  /// "der", "die", "das", or null for anything that isn't a noun with a gender.
  final String? art;

  /// noun, verb, adj, adv, pron, prep, conj, det, num, particle, other or name.
  final String pos;

  /// The plural without its article ("U-Boote"), "no plural", or null when it doesn't apply.
  final String? plural;

  /// Verb or adjective forms on one line: "fährt · fuhr · ist gefahren".
  final String? forms;

  final String gloss;

  /// "A1" or "A2"; null when the word has no level (new words, names, rarer words).
  final String? cefr;

  /// "word" (in the word list), "new" (a story's new word) or "name".
  final String kind;

  bool get isName => kind == 'name' || pos == 'name';
  bool get isNew => kind == 'new';

  Gender? get gender => switch (art) { 'der' => Gender.der, 'die' => Gender.die, 'das' => Gender.das, _ => null };

  bool get isNoun => gender != null;

  bool get hasPlural => plural != null && plural!.isNotEmpty && plural != 'no plural';

  /// A plural-only noun (die Leute, die Eltern): the word list gives art "die", no plural and
  /// "(plural only)" in the gloss. Coloured as a plural, not as a feminine noun.
  bool get pluralOnly =>
      isNoun && art == 'die' && (plural == null || plural!.isEmpty) && gloss.contains('plural only');

  /// "das U-Boot" for a noun, the bare head otherwise.
  String get display => art == null ? head : '$art $head';

  /// The line under the word on its card: "die U-Boote" or "no plural" for a noun, the forms
  /// for a verb or adjective, or null.
  String? get subline {
    if (isNoun) {
      if (plural == null || plural!.isEmpty) return null;
      return hasPlural ? 'die $plural' : 'no plural';
    }
    return (forms == null || forms!.isEmpty) ? null : forms;
  }

  /// Reads one entry; null when it lacks a head or a gloss.
  static Lemma? fromJson(String id, Object? j, {String? kind}) {
    if (j is! Map) return null;
    final head = j['head'], gloss = j['gloss'];
    if (head is! String || gloss is! String) return null;
    String? str(String k) => j[k] is String ? j[k] as String : null;
    final art = str('art');
    return Lemma(
      id: id,
      head: head,
      art: const {'der', 'die', 'das'}.contains(art) ? art : null,
      pos: str('pos') ?? 'other',
      plural: str('plural'),
      forms: str('forms'),
      gloss: gloss,
      cefr: const {'A1', 'A2'}.contains(str('cefr')) ? str('cefr') : null,
      kind: str('kind') ?? kind ?? (str('pos') == 'name' ? 'name' : 'word'),
    );
  }
}

/// The word list: lemmas by id, and every inflected form to the lemmas it can belong to
/// (`"fährt": ["fahren"]`). Read exactly as docs/STORY-FORMAT.md describes.
class Lexicon {
  Lexicon({this.version = 1, this.sources = const [], Map<String, Lemma>? lemmas, Map<String, List<String>>? forms})
      : lemmas = lemmas ?? {},
        forms = forms ?? {};

  final int version;
  final List<String> sources;
  final Map<String, Lemma> lemmas;
  final Map<String, List<String>> forms;

  static final empty = Lexicon();

  static const asset = 'assets/lexicon/lexicon.json';

  Lemma? operator [](String id) => lemmas[id];

  /// The lemma ids a surface form can belong to: the forms table, then the id itself, then the
  /// same two in lower case (a capitalised first word of a sentence).
  List<String> lemmasFor(String surface) {
    for (final s in {surface, surface.toLowerCase()}) {
      final hit = forms[s];
      if (hit != null && hit.isNotEmpty) return hit;
      if (lemmas.containsKey(s)) return [s];
    }
    return const [];
  }

  factory Lexicon.fromJson(Map<String, dynamic> j) {
    final lemmas = <String, Lemma>{};
    final raw = j['lemmas'];
    if (raw is Map) {
      for (final e in raw.entries) {
        final l = Lemma.fromJson('${e.key}', e.value);
        if (l != null) lemmas[l.id] = l;
      }
    }
    final forms = <String, List<String>>{};
    final f = j['forms'];
    if (f is Map) {
      for (final e in f.entries) {
        if (e.value is List) forms['${e.key}'] = [for (final x in e.value as List) if (x is String) x];
      }
    }
    return Lexicon(
      version: (j['version'] as num?)?.toInt() ?? 1,
      sources: [
        for (final s in (j['sources'] as List? ?? const []))
          if (s is Map) '${s['attribution'] ?? s['name'] ?? ''}' else '$s'
      ],
      lemmas: lemmas,
      forms: forms,
    );
  }

  /// The likeliest lemma for a surface form with no link: of the candidates, the one with the
  /// shortest head, so "fährt" gives fahren rather than abfahren. Null when nothing matches.
  String? best(String surface) {
    final ids = lemmasFor(surface);
    if (ids.isEmpty) return null;
    int len(String id) => this[id]?.head.length ?? 1 << 20;
    return ids.reduce((a, b) => len(b) < len(a) ? b : a);
  }

  static Lexicon parse(String json) => Lexicon.fromJson(jsonDecode(json) as Map<String, dynamic>);

  static Future<Lexicon>? _loading;

  /// The bundled lexicon, loaded once. An unreadable asset gives an empty lexicon.
  static Future<Lexicon> load([AssetBundle? bundle]) {
    if (bundle != null) return _read(bundle);
    return _loading ??= _read(rootBundle);
  }

  /// Forgets the cached lexicon (tests).
  static void reset() => _loading = null;

  static Future<Lexicon> _read(AssetBundle bundle) async {
    try {
      return parse(await bundle.loadString(asset));
    } catch (_) {
      return Lexicon();
    }
  }
}
