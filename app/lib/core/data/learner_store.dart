import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'flashcard_store.dart' show FlashDeck, allFlashDecks;

enum WordState { assumedKnown, learning, probablyKnown }

/// Library order. Unread first is the default; each mode keeps the incoming order (newest first) within it.
enum LibrarySort { unreadFirst, newest, level }

/// Learner profile, display settings and the passive known-word model. Kept on the phone only.
class LearnerStore extends ChangeNotifier {
  LearnerStore._(this._p);
  final SharedPreferences _p;

  static Future<LearnerStore> load() async => LearnerStore._(await SharedPreferences.getInstance());

  bool get onboarded => _p.getBool('onboarded') ?? false;
  int get level => (_p.getInt('level') ?? 1).clamp(1, 2);
  List<String> get interests => _p.getStringList('interests') ?? const [];

  /// Nouns in the story text coloured by gender (der blue, die red, das green, plural amber).
  /// On by default; the word card always shows the colours.
  bool get genderColours => _p.getBool('genderColours') ?? true;
  Future<void> setGenderColours(bool v) async {
    await _p.setBool('genderColours', v);
    notifyListeners();
  }

  /// Reader layout: flowing paragraphs (default) or one sentence per line.
  bool get paragraphLayout => _p.getBool('paragraphLayout') ?? true;
  Future<void> setParagraphLayout(bool v) async {
    await _p.setBool('paragraphLayout', v);
    notifyListeners();
  }
  /// Reader text size: 0 S, 1 M (default), 2 L, 3 XL.
  /// The system text size still applies on top; this only sizes the story text.
  int get readerSize => (_p.getInt('readerSize') ?? 1).clamp(0, 3);
  Future<void> setReaderSize(int v) async {
    await _p.setInt('readerSize', v.clamp(0, 3));
    notifyListeners();
  }

  Future<void> completeOnboarding({required int level, required List<String> interests}) async {
    await _p.setInt('level', level);
    await _p.setStringList('interests', interests);
    await _p.setBool('onboarded', true);
    notifyListeners();
  }

  // ---- read-aloud ----
  /// Speech rate multiplier, 0.6-1.2.
  double get ttsSpeed => _p.getDouble('ttsSpeed') ?? 1.0;
  Future<void> setTtsSpeed(double v) async {
    await _p.setDouble('ttsSpeed', v.clamp(0.6, 1.2));
    notifyListeners();
  }

  Future<void> setLevel(int v) async {
    await _p.setInt('level', v.clamp(1, 2));
    notifyListeners();
  }

  // ---- quiz results ----
  Map<String, int> get quizScores =>
      Map<String, int>.from(jsonDecode(_p.getString('quizScores') ?? '{}') as Map);

  /// Number of questions in each scored quiz (missing for scores saved before 15 Nov 2026).
  Map<String, int> get quizTotals =>
      Map<String, int>.from(jsonDecode(_p.getString('quizTotals') ?? '{}') as Map);
  Future<void> recordQuiz(String storyId, int correct, {int? total}) async {
    final q = quizScores..[storyId] = correct;
    await _p.setString('quizScores', jsonEncode(q));
    if (total != null) await _p.setString('quizTotals', jsonEncode(quizTotals..[storyId] = total));
    notifyListeners();
  }

  // ---- reading progress: lives around the story, never inside it. No streaks, no guilt. ----
  /// The clock, replaceable in tests.
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  /// Today's time, through [clock]. Screens call this; only tests replace [clock].
  static DateTime now() => clock();

  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Seconds read on each local day ("yyyy-mm-dd"), from the reader's timer (decision 12 in
  /// docs/NEXT-PLAN.md). Counting started with this build, so earlier days have none.
  Map<String, int> get readingSeconds {
    try {
      final raw = jsonDecode(_p.getString('readingTime') ?? '{}') as Map<String, dynamic>;
      return {for (final e in raw.entries) if (e.value is num) e.key: (e.value as num).toInt()};
    } catch (_) {
      return {};
    }
  }

  /// Adds [seconds] of reading to the local day of [at].
  Future<void> addReadingTime(DateTime at, int seconds) async {
    if (seconds <= 0) return;
    final all = readingSeconds;
    final d = _day(at);
    all[d] = (all[d] ?? 0) + seconds;
    await _p.setString('readingTime', jsonEncode(all));
  }

  /// Minutes read this week (Monday to today), rounded down.
  int get minutesThisWeek => minutesInWeek(mondayOf(now()));

  /// The Monday that starts the week of [d], at midnight.
  static DateTime mondayOf(DateTime d) => DateTime(d.year, d.month, d.day - (d.weekday - 1));

  /// Minutes read in the seven days from [monday], rounded down.
  int minutesInWeek(DateTime monday) {
    final all = readingSeconds;
    var s = 0;
    for (var i = 0; i < 7; i++) {
      s += all[_day(DateTime(monday.year, monday.month, monday.day + i))] ?? 0;
    }
    return s ~/ 60;
  }

  /// Minutes read in month [ym] ("yyyy-mm"), rounded down.
  int minutesInMonth(String ym) {
    var s = 0;
    for (final e in readingSeconds.entries) {
      if (e.key.startsWith('$ym-')) s += e.value;
    }
    return s ~/ 60;
  }

  // ---- monthly snapshots (decision 11): saved from this build, because the review log is capped
  // and past stability isn't kept. Each month keeps the last figures seen in it. ----
  static String monthKey(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';

  /// "yyyy-mm" to {"known": words known, "cover": A1 coverage in whole per cent}.
  Map<String, Map<String, int>> get monthly {
    try {
      final raw = jsonDecode(_p.getString('monthly') ?? '{}') as Map<String, dynamic>;
      return {
        for (final e in raw.entries)
          if (e.value is Map)
            e.key: {
              for (final f in (e.value as Map).entries)
                if (f.value is num) f.key as String: (f.value as num).toInt()
            }
      };
    } catch (_) {
      return {};
    }
  }

  /// Saves the month of [at]'s figures. Writes only when they changed; listeners aren't told, so
  /// a screen can call this while it builds its own figures.
  Future<void> recordMonth(DateTime at, {required int known, required int cover}) async {
    final all = monthly;
    final k = monthKey(at);
    final had = all[k];
    if (had != null && had['known'] == known && had['cover'] == cover) return;
    all[k] = {'known': known, 'cover': cover};
    await _p.setString('monthly', jsonEncode(all));
  }

  /// The Monday whose "Your week" card was closed ("yyyy-mm-dd").
  String? get weekCardClosed => _p.getString('weekCardClosed');
  Future<void> closeWeekCard(DateTime monday) async {
    await _p.setString('weekCardClosed', _day(monday));
    notifyListeners();
  }

  /// True on a Monday whose card hasn't been closed.
  bool get showWeekCard {
    final today = now();
    return today.weekday == DateTime.monday && weekCardClosed != _day(mondayOf(today));
  }

  /// One entry per finished reading: {"id": story id, "day": "yyyy-mm-dd", "words": running words}.
  List<Map<String, dynamic>> get readLog {
    try {
      final raw = jsonDecode(_p.getString('readLog') ?? '[]') as List;
      return [for (final e in raw) if (e is Map) e.cast<String, dynamic>()];
    } catch (_) {
      return const [];
    }
  }

  /// Stories read to the end. A quiz score also counts: the quiz opens only at the end of a story,
  /// and scores saved before the reading log existed would otherwise look unread.
  Set<String> get finishedIds => {for (final e in readLog) e['id'] as String, ...quizScores.keys};

  /// Records a finished story. Finishing the same story twice on one day counts once.
  Future<void> finishStory(String storyId, {required int words}) async {
    final day = _day(clock());
    final log = readLog;
    if (!log.any((e) => e['id'] == storyId && e['day'] == day)) {
      log.add({'id': storyId, 'day': day, 'words': words});
      await _p.setString('readLog', jsonEncode(log));
    }
    if (continueId == storyId) await _p.remove('continueId');
    await setReadOffset(storyId, 0);
    notifyListeners();
  }

  /// Monday of the current week (local time), at midnight.
  static DateTime weekStart(DateTime now) => DateTime(now.year, now.month, now.day - (now.weekday - 1));

  /// Days of this week (0 = Monday) with at least one finished story.
  Set<int> get daysReadThisWeek {
    final start = weekStart(clock());
    final days = <int>{};
    for (var i = 0; i < 7; i++) {
      final d = _day(DateTime(start.year, start.month, start.day + i));
      if (readLog.any((e) => e['day'] == d)) days.add(i);
    }
    return days;
  }

  /// Stories finished this week (Monday to Sunday).
  int get storiesThisWeek {
    final start = weekStart(clock());
    final days = {for (var i = 0; i < 7; i++) _day(DateTime(start.year, start.month, start.day + i))};
    return readLog.where((e) => days.contains(e['day'])).length;
  }

  int get wordsRead => readLog.fold(0, (n, e) => n + ((e['words'] as num?)?.toInt() ?? 0));

  /// Stories a week the learner aims for, 1 to 7. Set by the learner; never enforced.
  int get weeklyGoal => (_p.getInt('weeklyGoal') ?? 3).clamp(1, 7);
  Future<void> setWeeklyGoal(int v) async {
    await _p.setInt('weeklyGoal', v.clamp(1, 7));
    notifyListeners();
  }

  /// Words met in stories and read without help (the passive model's known and probably-known words).
  int get wordsKnown => _words.values.where((e) => (e as Map)['s'] != WordState.learning.index).length;

  LibrarySort get librarySort =>
      LibrarySort.values.firstWhere((s) => s.name == _p.getString('librarySort'), orElse: () => LibrarySort.unreadFirst);
  Future<void> setLibrarySort(LibrarySort v) async {
    await _p.setString('librarySort', v.name);
    notifyListeners();
  }

  /// Stories the learner archived: hidden from the main library list, nothing else changes (reading
  /// history, quiz scores and progress stay).
  Set<String> get archivedIds => (_p.getStringList('archived') ?? const <String>[]).toSet();
  Future<void> setArchived(String storyId, bool archived) async {
    final ids = archivedIds;
    if (!(archived ? ids.add(storyId) : ids.remove(storyId))) return;
    await _p.setStringList('archived', ids.toList()..sort());
    notifyListeners();
  }

  /// Stories the learner removed from the library: never shown again on this phone.
  Set<String> get hiddenIds => (_p.getStringList('hidden') ?? const <String>[]).toSet();
  Future<void> hideStory(String storyId) async {
    final ids = hiddenIds;
    if (!ids.add(storyId)) return;
    await _p.setStringList('hidden', ids.toList()..sort());
    notifyListeners();
  }

  /// The story last scrolled into and not yet finished, for "Continue reading". Opening a story
  /// without reading on does not replace it.
  String? get continueId => _p.getString('continueId');

  /// How far down the story the learner had scrolled, in logical pixels.
  double readOffset(String storyId) {
    try {
      return ((jsonDecode(_p.getString('readOffsets') ?? '{}') as Map)[storyId] as num?)?.toDouble() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// Saved while scrolling. Listeners hear only when "Continue reading" changes, not on every scroll.
  Future<void> setReadOffset(String storyId, double offset) async {
    Map<String, dynamic> all;
    try {
      all = (jsonDecode(_p.getString('readOffsets') ?? '{}') as Map).cast<String, dynamic>();
    } catch (_) {
      all = {};
    }
    if (offset <= 0) {
      all.remove(storyId);
    } else {
      all[storyId] = offset.roundToDouble();
    }
    await _p.setString('readOffsets', jsonEncode(all));
    if (offset > 0 && continueId != storyId) {
      await _p.setString('continueId', storyId);
      notifyListeners();
    } else if (offset <= 0 && continueId == storyId) {
      await _p.remove('continueId');
      notifyListeners();
    }
  }

  // ---- passive known-word model ----
  Map<String, dynamic> get _words => jsonDecode(_p.getString('words') ?? '{}') as Map<String, dynamic>;

  Future<void> _saveWords(Map<String, dynamic> w) => _p.setString('words', jsonEncode(w));

  /// Tapping a word marks it "learning" and adds it to review.
  Future<void> tapped(String word) async {
    final w = _words;
    w[word] = {'s': WordState.learning.index, 'seen': 0};
    await _saveWords(w);
    notifyListeners();
  }

  /// Called once per finished story with every word seen but not tapped.
  /// Seen untapped in 3+ stories => "probably known". No user effort required.
  Future<void> seenUntapped(Iterable<String> words) async {
    final w = _words;
    for (final word in words) {
      final e = (w[word] as Map<String, dynamic>?) ?? {'s': WordState.assumedKnown.index, 'seen': 0};
      e['seen'] = (e['seen'] as int) + 1;
      if (e['s'] == WordState.learning.index && (e['seen'] as int) >= 3) e['s'] = WordState.probablyKnown.index;
      w[word] = e;
    }
    await _saveWords(w);
  }

  List<String> get learningWords =>
      [for (final e in _words.entries) if ((e.value as Map)['s'] == WordState.learning.index) e.key];

  /// Words the passive model counts as known (assumed or probably known). Flashcards skip them.
  Set<String> get knownWords =>
      {for (final e in _words.entries) if ((e.value as Map)['s'] != WordState.learning.index) e.key};

  /// "Know it" on a flashcard: the learner says they know the word.
  Future<void> markKnown(String word) async {
    final w = _words;
    final e = (w[word] as Map<String, dynamic>?) ?? {'seen': 0};
    e['s'] = WordState.assumedKnown.index;
    w[word] = e;
    await _saveWords(w);
    notifyListeners();
  }

  // ---- flashcards (docs/FLASHCARDS.md §2) ----
  /// New flashcards a day, 5 to 20. Reviews have no cap.
  int get newCardsPerDay => (_p.getInt('newCardsPerDay') ?? 10).clamp(5, 20);
  Future<void> setNewCardsPerDay(int v) async {
    await _p.setInt('newCardsPerDay', v.clamp(5, 20));
    notifyListeners();
  }

  /// Decks switched on. All are on until the learner turns one off.
  Set<FlashDeck> get flashDecks {
    final off = _p.getStringList('flashDecksOff') ?? const [];
    return {for (final d in allFlashDecks) if (!off.contains(d.name)) d};
  }

  Future<void> setFlashDeck(FlashDeck deck, bool on) async {
    final off = <String>{...?_p.getStringList('flashDecksOff')};
    on ? off.remove(deck.name) : off.add(deck.name);
    await _p.setStringList('flashDecksOff', off.toList());
    notifyListeners();
  }
}
