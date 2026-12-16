import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:fsrs/fsrs.dart' as fsrs;
import 'package:path_provider/path_provider.dart';

import '../models/lexicon.dart';
import '../models/story.dart';

/// The three answer buttons. Hard is left out to keep it simple (docs/FLASHCARDS.md §1).
enum FlashRating { again, good, easy }

/// Where a card's word comes from. Story words are words tapped while reading; A1 is the bundled
/// A1 deck (assets/flashcards/deck-a1.json).
enum FlashDeck { story, a1 }

/// In the order new cards come: story words, then A1.
const allFlashDecks = {FlashDeck.story, FlashDeck.a1};

/// A card counts as known once its FSRS stability reaches this many days (decision 13).
const knownStabilityDays = 21.0;

/// The sentence a story word was met in. A copy, so the card keeps it if the story is deleted.
class SentenceRef {
  const SentenceRef({
    required this.storyId,
    required this.paragraph,
    required this.sentence,
    required this.de,
    required this.en,
    this.form,
  });

  /// Sentence [s] of paragraph [p]; [form] is the word as the story wrote it ("fährt").
  factory SentenceRef.of(String storyId, int p, int s, Sentence sentence, {String? form}) => SentenceRef(
        storyId: storyId,
        paragraph: p,
        sentence: s,
        de: sentence.de,
        en: sentence.en,
        form: form,
      );

  final String storyId;
  final int paragraph, sentence;

  /// The German sentence, punctuation included, and the English.
  final String de, en;

  /// The form of the word in this sentence, marked on the flashcard.
  final String? form;

  Map<String, dynamic> toJson() =>
      {'story': storyId, 'p': paragraph, 's': sentence, 'de': de, 'en': en, if (form != null) 'form': form};

  static SentenceRef? fromJson(Object? j) {
    if (j is! Map) return null;
    try {
      return SentenceRef(
        storyId: j['story'] as String,
        paragraph: (j['p'] as num).toInt(),
        sentence: (j['s'] as num).toInt(),
        de: j['de'] as String,
        en: (j['en'] as String?) ?? '',
        form: j['form'] as String?,
      );
    } catch (_) {
      return null;
    }
  }
}

/// One word's card. A card with no FSRS state yet is new: it has not been answered.
///
/// Keyed by lemma id. Story words are saved from their first tap. A1 words are saved from their
/// first answer; until then they live only in the bundled deck.
class FlashCard {
  FlashCard({
    required this.word,
    required this.deck,
    this.head,
    this.art,
    this.sub,
    this.gloss,
    this.first,
    this.latest,
    this.known = false,
    this.sorted = false,
  });

  /// The lemma id.
  final String word;
  final FlashDeck deck;

  /// The word as shown ("das U-Boot"), its article (for the gender colour), the plural or forms
  /// line under it, and a short English gloss.
  String? head, art, sub, gloss;

  /// [head], falling back to the lemma id.
  String get shown => head ?? word;

  /// Copies what the card shows from a lemma, keeping anything already set.
  void fill(Lemma? l) {
    if (l == null) return;
    head ??= l.display;
    art ??= l.art;
    sub ??= l.subline;
    gloss ??= l.gloss;
  }

  /// A card for [l], not yet answered.
  static FlashCard of(Lemma l, FlashDeck deck) =>
      FlashCard(word: l.id, deck: deck, head: l.display, art: l.art, sub: l.subline, gloss: l.gloss);

  /// The first sentence the word was met in, and the latest. Story words only.
  SentenceRef? first, latest;

  /// Removed with "Know it". Never shown again.
  bool known;

  /// Answered in the quick sort (Know it or Not sure). A sorted word is never hidden by the
  /// passive model's known words again (decision 15 in docs/NEXT-PLAN.md).
  bool sorted;

  fsrs.Card? _fsrs;

  /// Local day (yyyy-mm-dd) of the first answer.
  String? _introduced;

  /// Order of saving, so older taps come first.
  int _seq = 0;

  bool get isNew => _fsrs == null;
  DateTime? get due => _fsrs?.due;

  /// FSRS stability in days: how long the memory holds before recall drops to 90%. Null until
  /// the first answer.
  double? get stability => _fsrs?.stability;

  /// Known (decision 13 in docs/NEXT-PLAN.md): removed with "Know it", or the card's stability
  /// has reached [knownStabilityDays].
  bool get counts => known || (stability ?? 0) >= knownStabilityDays;
  int? get fsrsId => _fsrs?.cardId;

  Map<String, dynamic> _toJson() => {
        'w': word,
        'deck': deck.name,
        if (head != null) 'head': head,
        if (art != null) 'art': art,
        if (sub != null) 'sub': sub,
        if (gloss != null) 'gloss': gloss,
        if (first != null) 'first': first!.toJson(),
        if (latest != null) 'latest': latest!.toJson(),
        if (known) 'known': true,
        if (sorted) 'sorted': true,
        if (_fsrs != null) 'fsrs': _fsrs!.toMap(),
        if (_introduced != null) 'day': _introduced,
        'seq': _seq,
      };

  static FlashCard _fromJson(Map<String, dynamic> j) {
    final c = FlashCard(
      word: j['w'] as String,
      deck: FlashDeck.values.byName(j['deck'] as String),
      head: j['head'] as String?,
      art: j['art'] as String?,
      sub: j['sub'] as String?,
      gloss: j['gloss'] as String?,
      first: SentenceRef.fromJson(j['first']),
      latest: SentenceRef.fromJson(j['latest']),
      known: j['known'] == true,
      sorted: j['sorted'] == true,
    );
    final f = j['fsrs'];
    if (f is Map) {
      final m = Map<String, dynamic>.from(f);
      // JSON may hand back a whole-number double as an int; fsrs expects doubles.
      for (final k in const ['stability', 'difficulty']) {
        final v = m[k];
        if (v is num) m[k] = v.toDouble();
      }
      c._fsrs = fsrs.Card.fromMap(m);
    }
    c._introduced = j['day'] as String?;
    c._seq = (j['seq'] as num?)?.toInt() ?? 0;
    return c;
  }
}

/// Where the flashcard JSON lives. Tests use [MemoryFlashcardPersistence]: real file I/O never
/// completes under a widget test's fake async.
abstract class FlashcardPersistence {
  /// The saved JSON, or null when nothing has been saved.
  Future<String?> read();
  Future<void> write(String data);

  /// Keeps unreadable data aside instead of losing it to the next save.
  Future<void> keepBroken(String data);
}

class MemoryFlashcardPersistence implements FlashcardPersistence {
  String? data, broken;

  @override
  Future<String?> read() async => data;

  @override
  Future<void> write(String d) async => data = d;

  @override
  Future<void> keepBroken(String d) async => broken = d;
}

/// `<documents>/flashcards.json`, written to a temporary file and then renamed over the old one.
class FileFlashcardPersistence implements FlashcardPersistence {
  /// [directory] overrides the app documents folder (used by tests).
  FileFlashcardPersistence({Directory? directory}) : _dir = directory;

  Directory? _dir;

  Future<File> _file(String name) async {
    final d = _dir ??= await getApplicationDocumentsDirectory();
    if (!await d.exists()) await d.create(recursive: true);
    return File('${d.path}${Platform.pathSeparator}$name');
  }

  @override
  Future<String?> read() async {
    final f = await _file('flashcards.json');
    if (!await f.exists()) return null;
    return f.readAsString();
  }

  @override
  Future<void> write(String data) async {
    final f = await _file('flashcards.json');
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(data, flush: true);
    await tmp.rename(f.path);
  }

  @override
  Future<void> keepBroken(String data) async {
    final f = await _file('flashcards.broken.json');
    await f.writeAsString(data, flush: true);
  }
}

/// Flashcards: the cards, their FSRS state and a capped review log (docs/FLASHCARDS.md §3).
///
/// Methods take the current local time as `now`; FSRS works in UTC and gets `now.toUtc()`.
class FlashcardStore extends ChangeNotifier {
  FlashcardStore(this._persist, {fsrs.Scheduler? scheduler, this.logCap = defaultLogCap})
      : _scheduler = scheduler ?? fsrs.Scheduler(desiredRetention: 0.9);

  /// FSRS needs only the card state to schedule; the log is kept for later insight.
  static const defaultLogCap = 2000;

  final int logCap;
  final FlashcardPersistence _persist;
  final fsrs.Scheduler _scheduler;
  final _cards = <String, FlashCard>{};
  final _log = <Map<String, dynamic>>[];
  int _next = 1;
  Future<void> _saving = Future<void>.value();

  /// Set when the file could not be read: saving is then off, so the real cards are never
  /// overwritten by an empty store.
  bool _readFailed = false;

  FlashCard? card(String word) => _cards[word];
  List<FlashCard> get cards => List.unmodifiable(_cards.values);
  List<Map<String, dynamic>> get log => List.unmodifiable(_log);

  static String day(DateTime t) {
    final d = t.toLocal();
    return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }

  Future<void> load() async {
    String? raw;
    try {
      raw = await _persist.read();
      _readFailed = false;
    } catch (e) {
      debugPrint('Flashcards not read, saving is off until a read works: $e');
      _readFailed = true;
      return;
    }
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      _cards.clear();
      _log.clear();
      var dropped = false;
      for (final c in j['cards'] as List) {
        try {
          final card = FlashCard._fromJson(Map<String, dynamic>.from(c as Map));
          _cards[card.word] = card;
        } catch (_) {
          dropped = true; // one unreadable card must not lose the others
        }
      }
      if (dropped) {
        try {
          await _persist.keepBroken(raw);
        } catch (_) {}
      }
      for (final r in (j['log'] as List?) ?? const []) {
        if (r is Map) _log.add(Map<String, dynamic>.from(r));
      }
      _next = (j['next'] as num?)?.toInt() ?? 1;
      for (final c in _cards.values) {
        if (c._seq >= _next) _next = c._seq + 1;
        final id = c.fsrsId;
        if (id != null && id >= _next) _next = id + 1;
      }
    } catch (_) {
      _cards.clear();
      _log.clear();
      _next = 1;
      try {
        await _persist.keepBroken(raw);
      } catch (_) {}
    }
    notifyListeners();
  }

  Map<String, dynamic> _toJson() => {
        'schema': 1,
        'next': _next,
        'cards': [for (final c in _cards.values) c._toJson()],
        'log': _log,
      };

  /// Saves are queued, so two writes never race on the temporary file.
  Future<void> _save() {
    if (_readFailed) return _saving;
    final data = jsonEncode(_toJson());
    _saving = _saving.then((_) => _persist.write(data)).catchError((Object e) {
      debugPrint('Flashcards not saved: $e');
    });
    return _saving;
  }

  FlashCard _keep(FlashCard c) {
    final had = _cards[c.word];
    if (had != null) return had;
    c._seq = _next++;
    return _cards[c.word] = c;
  }

  /// A word tapped in a story: gives its lemma a Story words card, or updates the latest
  /// sentence. Names never make cards.
  Future<void> recordTap(Lemma lemma, {required SentenceRef sentence}) async {
    if (lemma.isName) return;
    final had = _cards[lemma.id];
    if (had != null && had.known) return;
    final c = _keep(had ?? FlashCard(word: lemma.id, deck: FlashDeck.story));
    c.first ??= sentence;
    c.latest = sentence;
    c.fill(lemma);
    notifyListeners();
    await _save();
  }

  /// Records an answer to [card] (a saved card, or a new one from [newCards]). A new card gets
  /// its FSRS state here and counts towards today's new cards.
  Future<FlashCard> review(FlashCard card, FlashRating rating, {required DateTime now, Duration? took}) async {
    final c = _keep(card);
    final at = now.toUtc();
    var f = c._fsrs;
    if (f == null) {
      f = fsrs.Card(cardId: _next++, due: at);
      c._introduced = day(now);
    }
    final r = _scheduler.reviewCard(f, _rating(rating), reviewDateTime: at, reviewDuration: took?.inMilliseconds);
    c._fsrs = r.card;
    _addLog({'w': c.word, 'r': rating.name, 'at': at.toIso8601String(), if (took != null) 'ms': took.inMilliseconds});
    notifyListeners();
    await _save();
    return c;
  }

  /// When [card] would next be due for each rating, without answering it. For the rating buttons.
  Map<FlashRating, Duration> intervals(FlashCard card, {required DateTime now}) {
    final at = now.toUtc();
    final f = card._fsrs ?? fsrs.Card(cardId: 0, due: at);
    return {
      for (final r in FlashRating.values)
        r: _scheduler.reviewCard(f, _rating(r), reviewDateTime: at).card.due.difference(at),
    };
  }

  /// "Know it": removes the word from flashcards for good. The caller also marks it known in
  /// the passive word model.
  Future<void> knowIt(FlashCard card, {required DateTime now}) async {
    final c = _keep(card);
    c.known = true;
    _addLog({'w': c.word, 'r': 'known', 'at': now.toUtc().toIso8601String()});
    notifyListeners();
    await _save();
  }

  /// The quick sort: every A1 word in [deck] order. Leaves out
  /// words already sorted, started or removed with "Know it", and decks not in [decks]. A word
  /// with a Story words card is sorted through that card.
  List<FlashCard> sortCandidates(
      {required List<FlashCard> deck, Set<String> known = const {}, Set<FlashDeck> decks = allFlashDecks}) {
    final out = <FlashCard>[];
    final seen = <String>{};
    for (final d in deck) {
      if (!decks.contains(d.deck) || !seen.add(d.word)) continue;
      if (d.deck != FlashDeck.a1 && !known.contains(d.word)) continue;
      final had = _cards[d.word];
      if (had != null && (had.sorted || had.known || !had.isNew)) continue;
      if (had != null) {
        had.head ??= d.head;
        had.art ??= d.art;
        had.sub ??= d.sub;
        had.gloss ??= d.gloss;
      }
      out.add(had ?? d);
    }
    return out;
  }

  /// Words known from flashcards: "Know it" (on a card or in the quick sort), or stability of
  /// [knownStabilityDays] or more. The reading model's guesses no longer count (decision 13).
  Set<String> get knownWords => {for (final c in _cards.values) if (c.counts) c.word};

  /// A1 coverage: the share of the words in [deck] in [known], from 0 to 1. Zero for an empty deck.
  static double coverage(Set<String> known, List<FlashCard> deck) {
    final words = {for (final d in deck) d.word};
    if (words.isEmpty) return 0;
    return words.where(known.contains).length / words.length;
  }

  /// [coverage] in whole per cent, rounded down.
  static int coveragePercent(Set<String> known, List<FlashCard> deck) => (coverage(known, deck) * 100 + 1e-9).floor();

  /// Words answered in the quick sort, either way.
  int get sortedCount => _cards.values.where((c) => c.sorted).length;

  /// A quick sort answer. Know it removes the word for good, as [knowIt] does; Not sure keeps it
  /// as a normal new card. Neither starts the card, so the day's new-card allowance is untouched.
  /// The caller also marks a known word in the passive word model.
  Future<void> sortAnswer(FlashCard card, {required bool knowIt, required DateTime now}) async {
    final c = _keep(card);
    c.sorted = true;
    if (knowIt) c.known = true;
    _addLog({'w': c.word, 'r': knowIt ? 'sort-known' : 'sort-unsure', 'at': now.toUtc().toIso8601String()});
    notifyListeners();
    await _save();
  }

  void _addLog(Map<String, dynamic> row) {
    _log.add(row);
    if (_log.length > logCap) _log.removeRange(0, _log.length - logCap);
  }

  static fsrs.Rating _rating(FlashRating r) => switch (r) {
        FlashRating.again => fsrs.Rating.again,
        FlashRating.good => fsrs.Rating.good,
        FlashRating.easy => fsrs.Rating.easy,
      };

  /// Cards answered on the local day of [now].
  int newToday(DateTime now) {
    final d = day(now);
    return _cards.values.where((c) => c._introduced == d).length;
  }

  /// Started cards whose review time has come, soonest first. No daily cap.
  List<FlashCard> dueCards(DateTime now, {Set<FlashDeck> decks = allFlashDecks}) {
    final at = now.toUtc();
    final out = [
      for (final c in _cards.values)
        if (!c.known && decks.contains(c.deck) && c.due != null && !c.due!.isAfter(at)) c
    ];
    out.sort((a, b) => a.due!.compareTo(b.due!));
    return out;
  }

  /// Today's new cards: [perDay] less those already started today. Story words come first
  /// (oldest tap first), then [deck] (the A1 list) in order. Skips started and removed cards,
  /// words in [known] (the passive model's known words) and decks not in [decks].
  ///
  /// A story word missing its head or gloss takes them from [deck].
  List<FlashCard> newCards(DateTime now,
          {required int perDay,
          List<FlashCard> deck = const [],
          Set<String> known = const {},
          Set<FlashDeck> decks = allFlashDecks}) =>
      _pickNew(perDay - newToday(now), deck: deck, known: known, decks: decks);

  /// A burst beyond the day's allowance ("10 more new cards"): the next [count] new cards, in the
  /// same order as [newCards], however many were started today. They are started today, so they
  /// never use up tomorrow's allowance.
  List<FlashCard> extraNewCards(
          {int count = 10,
          List<FlashCard> deck = const [],
          Set<String> known = const {},
          Set<FlashDeck> decks = allFlashDecks}) =>
      _pickNew(count, deck: deck, known: known, decks: decks);

  /// "Practise ahead": started cards not yet due but due within [days], soonest first, at most
  /// [limit]. They are answered and scheduled through FSRS as normal.
  List<FlashCard> aheadCards(DateTime now,
      {int days = 3, int limit = 20, Set<FlashDeck> decks = allFlashDecks}) {
    final at = now.toUtc();
    final until = at.add(Duration(days: days));
    final out = [
      for (final c in _cards.values)
        if (!c.known && decks.contains(c.deck) && c.due != null && c.due!.isAfter(at) && !c.due!.isAfter(until)) c
    ];
    out.sort((a, b) => a.due!.compareTo(b.due!));
    return out.take(limit).toList();
  }

  List<FlashCard> _pickNew(int left,
      {required List<FlashCard> deck, required Set<String> known, required Set<FlashDeck> decks}) {
    final out = <FlashCard>[];
    if (left <= 0) return out;
    final byWord = {for (final d in deck) d.word: d};
    if (decks.contains(FlashDeck.story)) {
      final story = [
        for (final c in _cards.values)
          if (c.deck == FlashDeck.story && c.isNew && !c.known && (c.sorted || !known.contains(c.word))) c
      ]..sort((a, b) => a._seq.compareTo(b._seq));
      for (final c in story.take(left)) {
        final d = byWord[c.word];
        if (d != null) {
          c.head ??= d.head;
          c.art ??= d.art;
          c.sub ??= d.sub;
          c.gloss ??= d.gloss;
        }
        out.add(c);
      }
    }
    final seen = <String>{};
    for (final d in deck) {
      if (out.length >= left) break;
      if (!decks.contains(d.deck) || !seen.add(d.word)) continue;
      // A saved card is skipped unless it is an unstarted A1 card kept by the quick sort's
      // Not sure; story cards were handled above.
      final had = _cards[d.word];
      if (had != null && (had.deck == FlashDeck.story || had.known || !had.isNew)) continue;
      // The passive model hides a word only until it has been sorted.
      if (known.contains(d.word) && !(had?.sorted ?? false)) continue;
      out.add(had ?? d);
    }
    return out;
  }
}
