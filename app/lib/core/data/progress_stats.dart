import 'flashcard_store.dart';

/// Figures for the Progress page, worked out from what the stores already keep. Pure functions,
/// so they can be tested without a screen. Times are local unless said otherwise.

const _reviewRatings = {'again', 'good', 'easy'};

/// A flashcard answer (Again, Good or Easy). "Know it" and quick sort rows are not reviews.
bool isReview(Map<String, dynamic> row) => _reviewRatings.contains(row['r']);

DateTime? _at(Map<String, dynamic> row) {
  final a = row['at'];
  return a is String ? DateTime.tryParse(a)?.toLocal() : null;
}

/// Flashcard reviews in the seven days from [monday]: how many, the minutes spent on them
/// (from each row's `ms`, rounded to the nearest minute, at least 1 once any time was spent)
/// and the days (0 = Monday) with at least one review.
({int reviews, int minutes, Set<int> days}) flashcardWeek(List<Map<String, dynamic>> log, DateTime monday) {
  final dayIndex = {
    for (var i = 0; i < 7; i++) FlashcardStore.day(DateTime(monday.year, monday.month, monday.day + i)): i,
  };
  var reviews = 0, ms = 0;
  final days = <int>{};
  for (final r in log) {
    if (!isReview(r)) continue;
    final at = _at(r);
    if (at == null) continue;
    final i = dayIndex[FlashcardStore.day(at)];
    if (i == null) continue;
    reviews++;
    days.add(i);
    final m = r['ms'];
    if (m is num && m > 0) ms += m.toInt();
  }
  final rounded = (ms + 30000) ~/ 60000;
  final minutes = ms == 0 ? 0 : (rounded < 1 ? 1 : rounded);
  return (reviews: reviews, minutes: minutes, days: days);
}

/// The share of reviews in the 30 days to [now] rated Good or Easy, in whole per cent. Null when
/// there are fewer than [minReviews] reviews, as a figure from a handful would mislead.
int? rememberedPercent(List<Map<String, dynamic>> log, DateTime now, {int minReviews = 10}) {
  final from = now.subtract(const Duration(days: 30));
  var all = 0, good = 0;
  for (final r in log) {
    if (!isReview(r)) continue;
    final at = _at(r);
    if (at == null || at.isBefore(from) || at.isAfter(now)) continue;
    all++;
    if (r['r'] != 'again') good++;
  }
  if (all < minReviews) return null;
  return (good * 100 / all).round();
}

/// Started cards due by the end of today (overdue included) and during tomorrow, in [decks].
/// Cards removed with "Know it" are never due.
({int today, int tomorrow}) dueCounts(Iterable<FlashCard> cards, DateTime now,
    {Set<FlashDeck> decks = allFlashDecks}) {
  final endToday = DateTime(now.year, now.month, now.day + 1);
  final endTomorrow = DateTime(now.year, now.month, now.day + 2);
  var today = 0, tomorrow = 0;
  for (final c in cards) {
    final due = c.due;
    if (c.known || due == null || !decks.contains(c.deck)) continue;
    if (due.isBefore(endToday)) {
      today++;
    } else if (due.isBefore(endTomorrow)) {
      tomorrow++;
    }
  }
  return (today: today, tomorrow: tomorrow);
}

/// One deck's words: known ([FlashCard.counts]), learning (answered at least once but not yet
/// known) and the deck's size. The rest are not started.
typedef DeckProgress = ({int known, int learning, int total});

/// Progress for each deck. The A1 deck is sized from the bundled [deck] (each word once per
/// level); a word's saved card counts wherever it came from. Story words are the saved cards in
/// the Story words deck.
Map<FlashDeck, DeckProgress> deckProgress(Iterable<FlashCard> cards, List<FlashCard> deck) {
  final byWord = {for (final c in cards) c.word: c};
  final out = <FlashDeck, DeckProgress>{};
  void add(FlashDeck d, FlashCard? c) {
    final p = out[d] ?? (known: 0, learning: 0, total: 0);
    final known = c != null && c.counts;
    final learning = !known && c != null && !c.isNew;
    out[d] = (
      known: p.known + (known ? 1 : 0),
      learning: p.learning + (learning ? 1 : 0),
      total: p.total + 1,
    );
  }

  final seen = <FlashDeck, Set<String>>{};
  for (final d in deck) {
    if (d.deck == FlashDeck.story) continue;
    if (!(seen[d.deck] ??= {}).add(d.word)) continue;
    add(d.deck, byWord[d.word]);
  }
  for (final c in cards) {
    if (c.deck == FlashDeck.story) add(FlashDeck.story, c);
  }
  for (final d in allFlashDecks) {
    out[d] ??= (known: 0, learning: 0, total: 0);
  }
  return out;
}

/// The average quiz score as ([mean], [outOf]): each story's last score, scaled to the most
/// common quiz length. A quiz saved before lengths were kept counts as [defaultTotal]
/// questions. Null when no quiz has been taken.
({double mean, int outOf})? averageQuiz(Map<String, int> scores, Map<String, int> totals, {int defaultTotal = 3}) {
  if (scores.isEmpty) return null;
  final lengths = <int, int>{};
  var share = 0.0;
  for (final e in scores.entries) {
    final total = totals[e.key] ?? defaultTotal;
    if (total <= 0) continue;
    lengths[total] = (lengths[total] ?? 0) + 1;
    share += e.value.clamp(0, total) / total;
  }
  if (lengths.isEmpty) return null;
  final n = lengths.values.fold(0, (a, b) => a + b);
  final outOf = (lengths.entries.toList()..sort((a, b) => b.value != a.value ? b.value - a.value : b.key - a.key))
      .first
      .key;
  return (mean: share / n * outOf, outOf: outOf);
}

/// Finished readings by level: one per entry in the reading log whose story's level is in
/// [levelOf]. Stories no longer in the library are left out.
Map<int, int> storiesByLevel(List<Map<String, dynamic>> readLog, Map<String, int> levelOf) {
  final out = <int, int>{};
  for (final e in readLog) {
    final level = levelOf[e['id']];
    if (level != null) out[level] = (out[level] ?? 0) + 1;
  }
  return out;
}

/// Different words looked up in stories: words tapped (Story words cards, which every tap
/// makes) together with the passive model's words still marked as learning.
int wordsLookedUp(Iterable<FlashCard> cards, Iterable<String> learningWords) =>
    {for (final c in cards) if (c.deck == FlashDeck.story) c.word, ...learningWords}.length;

/// Flashcard reviews in each month ("yyyy-mm"), local time. The log is capped, so older months
/// may be short.
Map<String, int> reviewsByMonth(List<Map<String, dynamic>> log) {
  final out = <String, int>{};
  for (final r in log) {
    if (!isReview(r)) continue;
    final at = _at(r);
    if (at == null) continue;
    final k = FlashcardStore.day(at).substring(0, 7);
    out[k] = (out[k] ?? 0) + 1;
  }
  return out;
}

/// Seconds as "5h 40m" or "40m", rounded down to the minute.
String shortDuration(int seconds) {
  final m = seconds ~/ 60;
  return m >= 60 ? '${m ~/ 60}h ${m % 60}m' : '${m}m';
}

/// [shortDuration] in words, for TalkBack: "5 hours 40 minutes".
String spokenDuration(int seconds) {
  final m = seconds ~/ 60;
  String unit(int n, String one) => '$n $one${n == 1 ? '' : 's'}';
  if (m < 60) return unit(m, 'minute');
  return m % 60 == 0 ? unit(m ~/ 60, 'hour') : '${unit(m ~/ 60, 'hour')} ${unit(m % 60, 'minute')}';
}

/// A whole number with thousands separated by commas: 6,120.
String grouped(int n) {
  final s = n.abs().toString();
  final b = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}
