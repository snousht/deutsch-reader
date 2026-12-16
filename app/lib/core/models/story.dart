import 'lexicon.dart';

/// Story format v1 (docs/STORY-FORMAT.md). A story links each word to a lemma in the app's lexicon;
/// its own `lex` adds story-only words (new words and names).

/// Story levels are kept as numbers (1 = A1, 2 = A2) and shown as CEFR labels.
String cefrLabel(int level) => level <= 1 ? 'A1' : 'A2';

/// "A1" to 1, "A2" to 2; anything else (or a number) as a number, defaulting to 1.
int levelFromJson(Object? v) {
  if (v is num) return v.toInt().clamp(1, 2);
  if (v is Map) return levelFromJson(v['value'] ?? v['cefr']);
  if (v is String) {
    final m = RegExp(r'[Aa]?([12])').firstMatch(v);
    if (m != null) return int.parse(m[1]!);
  }
  return 1;
}

/// One piece of a sentence: a word (with its lemma id), a space or punctuation.
class Token {
  const Token({required this.w, this.l, this.g, this.pl});

  /// The text exactly as it appears in the story.
  final String w;

  /// Lemma id for a word; null for spaces and punctuation.
  final String? l;

  /// A gloss for this word in this sentence, when the lemma's gloss doesn't fit.
  final String? g;

  /// True when this noun is plural here (its colour is the plural colour). Null: worked out
  /// from the lemma's plural.
  final bool? pl;

  bool get isSpace => w.trim().isEmpty;

  factory Token.fromJson(Object? j) {
    if (j is String) return Token(w: j);
    final m = j as Map;
    return Token(
      w: m['w'] as String,
      l: m['l'] as String?,
      g: m['g'] as String?,
      pl: m['pl'] is bool ? m['pl'] as bool : null,
    );
  }

  Map<String, dynamic> toJson() => {'w': w, if (l != null) 'l': l, if (g != null) 'g': g, if (pl != null) 'pl': pl};
}

final _wordChar = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// Splits plain German text into tokens, linking each word through the lexicon's forms. Used for
/// quiz questions written without tokens.
List<Token> tokenize(String text, Lexicon lex) {
  final out = <Token>[];
  final re = RegExp(r"(\s+)|([\p{L}\p{N}][\p{L}\p{N}\-’']*)|([^\s\p{L}\p{N}]+)", unicode: true);
  for (final m in re.allMatches(text)) {
    if (m[2] != null) {
      out.add(Token(w: m[2]!, l: lex.best(m[2]!)));
    } else {
      out.add(Token(w: m[0]!));
    }
  }
  return out;
}

/// A word token resolved against the lexicon. Null for spaces, punctuation and unknown words.
class Word {
  Word(this.text, this.lemma, this.gloss, {this.plural = false});

  /// The form in the story ("fährt").
  final String text;
  final Lemma lemma;

  /// The gloss for this sentence: the token's own, else the lemma's.
  final String gloss;

  /// A plural noun here.
  final bool plural;

  /// The key for flashcards and the known-word model.
  String get id => lemma.id;

  /// True when the story form differs from the dictionary form ("In the story: fährt").
  bool get differsFromHead => text.toLowerCase() != lemma.head.toLowerCase();
}

class Sentence {
  Sentence(this.de, this.en, this.tokens);
  final String de, en;
  final List<Token> tokens;

  factory Sentence.fromJson(Map<String, dynamic> j) {
    final tokens = [for (final t in j['t'] as List) Token.fromJson(t)];
    return Sentence((j['de'] as String?) ?? tokens.map((t) => t.w).join(), (j['en'] as String?) ?? '', tokens);
  }
}

class QuizItem {
  QuizItem(this.de, this.en, this.tokens, this.options, this.answer);

  /// The question in German and English.
  final String de, en;
  final List<Token> tokens;
  final List<String> options;
  final int answer;
}

/// The story's read-aloud: an mp3 (bundled with the app) and one `[startMs, endMs]` span per
/// sentence, paragraphs flattened in reading order.
class StoryAudio {
  StoryAudio({required this.url, required this.voice, required this.timings});

  /// An asset path ("assets/audio/<id>.mp3").
  final String url;
  final String voice;
  final List<(int, int)> timings;

  /// Null for anything malformed: a story without usable audio falls back to the phone voice.
  static StoryAudio? fromJson(Object? j) {
    if (j is! Map || j['url'] is! String || j['timings'] is! List) return null;
    final spans = <(int, int)>[];
    for (final t in j['timings'] as List) {
      if (t is! List || t.length != 2 || t[0] is! num || t[1] is! num) return null;
      final a = (t[0] as num).round(), b = (t[1] as num).round();
      if (a < 0 || b < a) return null;
      spans.add((a, b));
    }
    if (spans.isEmpty) return null;
    return StoryAudio(url: j['url'] as String, voice: (j['voice'] as String?) ?? '', timings: spans);
  }

  Map<String, dynamic> toJson() => {
        'url': url,
        'voice': voice,
        'timings': [for (final t in timings) [t.$1, t.$2]],
      };
}

class Story {
  Story({
    required this.id,
    required this.version,
    required this.titleDe,
    required this.titleEn,
    required this.level,
    required this.paragraphs,
    required this.quiz,
    Lexicon? lexicon,
    this.lex = const {},
    this.audio,
  }) : lexicon = lexicon ?? Lexicon.empty;

  final String id, titleDe, titleEn;
  String get title => titleDe;
  final int version, level;

  /// The app's word list, and the story's own words (new words and names), which win.
  final Lexicon lexicon;
  final Map<String, Lemma> lex;
  final List<List<Sentence>> paragraphs;
  final List<QuizItem> quiz;
  final StoryAudio? audio;

  Lemma? lemma(String id) => lex[id] ?? lexicon[id];

  /// The word a token stands for, or null for spaces, punctuation and words in no lexicon.
  Word? resolve(Token t) {
    if (t.isSpace) return null;
    var id = t.l;
    if (id == null) {
      if (!_wordChar.hasMatch(t.w)) return null;
      for (final s in {t.w, t.w.toLowerCase()}) {
        if (lex.containsKey(s)) {
          id = s;
          break;
        }
      }
      id ??= lexicon.best(t.w);
      if (id == null) return null;
    }
    final e = lemma(id);
    if (e == null) return null;
    return Word(t.w, e, t.g ?? e.gloss, plural: t.pl ?? _looksPlural(t.w, e));
  }

  /// A noun form that matches the plural (or the dative plural, plural + n) and not the singular.
  static bool _looksPlural(String w, Lemma e) {
    if (e.pluralOnly) return true;
    if (!e.isNoun || !e.hasPlural || w == e.head) return false;
    final p = e.plural!;
    return w == p || w == '${p}n';
  }

  /// Every word in the story, in order (repeats kept).
  Iterable<Word> get words sync* {
    for (final p in paragraphs) {
      for (final s in p) {
        for (final t in s.tokens) {
          final w = resolve(t);
          if (w != null) yield w;
        }
      }
    }
  }

  /// Lemma ids of the story's words that make flashcards (names never do).
  Set<String> get vocabularyIds => {for (final w in words) if (!w.lemma.isName) w.id};

  /// Running words (not spaces or punctuation), for the progress page.
  int get wordCount {
    var n = 0;
    for (final p in paragraphs) {
      for (final s in p) {
        for (final t in s.tokens) {
          if (!t.isSpace && _wordChar.hasMatch(t.w)) n++;
        }
      }
    }
    return n;
  }

  /// Lemma ids marked as new words in this story.
  List<String> get newWords => [for (final e in lex.values) if (e.isNew) e.id];

  factory Story.fromJson(Map<String, dynamic> j, [Lexicon? lexicon]) {
    final lexi = lexicon ?? Lexicon.empty;
    final own = <String, Lemma>{};
    final raw = j['lex'];
    if (raw is Map) {
      for (final e in raw.entries) {
        final l = Lemma.fromJson('${e.key}', e.value, kind: 'new');
        if (l != null) own[l.id] = l;
      }
    }
    final title = j['title'] as Map;
    return Story(
      id: j['id'] as String,
      version: (j['version'] as num?)?.toInt() ?? 1,
      titleDe: title['de'] as String,
      titleEn: (title['en'] as String?) ?? '',
      level: levelFromJson(j['level']),
      lexicon: lexi,
      lex: own,
      paragraphs: [
        for (final p in j['paragraphs'] as List)
          [for (final s in p as List) Sentence.fromJson(Map<String, dynamic>.from(s as Map))]
      ],
      quiz: [
        for (final q in (j['quiz'] as List? ?? const []))
          QuizItem(
            q['de'] as String,
            (q['en'] as String?) ?? '',
            q['t'] is List ? [for (final t in q['t'] as List) Token.fromJson(t)] : tokenize(q['de'] as String, lexi),
            List<String>.from(q['opts'] as List),
            (q['a'] as num).toInt(),
          )
      ],
      audio: StoryAudio.fromJson(j['audio']),
    );
  }
}

/// Manifest row from assets/library/index.json.
class StorySummary {
  StorySummary(this.id, this.titleDe, this.titleEn, this.level, this.tags, {this.seriesId, this.part, this.sentences});
  final String id, titleDe, titleEn;
  String get title => titleDe;
  final int level;
  final List<String> tags;

  /// Sentences in the story, when the index says.
  final int? sentences;

  /// Series this story is an episode of, and its episode number (`series: {id, part}`).
  final String? seriesId;
  final int? part;

  /// Reads the `series` value; anything malformed means "not in a series".
  static ({String? id, int? part}) seriesOf(Object? j) {
    if (j is Map && j['id'] is String && j['part'] is num) return (id: j['id'] as String, part: (j['part'] as num).toInt());
    return (id: null, part: null);
  }

  factory StorySummary.fromJson(Map<String, dynamic> j) => StorySummary(
        j['id'] as String,
        j['title']['de'] as String,
        (j['title']['en'] as String?) ?? '',
        levelFromJson(j['level']),
        List<String>.from(j['tags'] as List? ?? const []),
        seriesId: seriesOf(j['series']).id,
        part: seriesOf(j['series']).part,
        sentences: (j['sentences'] as num?)?.toInt(),
      );
}
