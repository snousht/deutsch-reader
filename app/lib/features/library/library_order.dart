import '../../core/data/learner_store.dart' show LibrarySort;
import '../../core/models/story.dart';

/// Orders [stories] for the library. The incoming order (the index's) counts as newest first, so every
/// mode keeps it as the tie-break.
List<StorySummary> orderStories(List<StorySummary> stories, LibrarySort sort, Set<String> finished) {
  final indexed = [for (var i = 0; i < stories.length; i++) (i, stories[i])];
  int key((int, StorySummary) e) => switch (sort) {
        LibrarySort.unreadFirst => finished.contains(e.$2.id) ? 1 : 0,
        LibrarySort.newest => 0,
        LibrarySort.level => e.$2.level,
      };
  indexed.sort((a, b) {
    final c = key(a).compareTo(key(b));
    return c != 0 ? c : a.$1.compareTo(b.$1);
  });
  return [for (final e in indexed) e.$2];
}

/// The story to suggest after [current]: unread, closest to the learner's [level] (at or below it
/// before above it), then in incoming order. Null when every story has been read.
StorySummary? nextStory(List<StorySummary> stories, Set<String> finished, int level, {String? current}) {
  StorySummary? best;
  int? bestScore;
  for (final s in stories) {
    if (s.id == current || finished.contains(s.id)) continue;
    final d = s.level - level;
    final score = d <= 0 ? -d * 2 : d * 2 + 1; // same level 0, one below 2, one above 3
    if (bestScore == null || score < bestScore) {
      best = s;
      bestScore = score;
    }
  }
  return best;
}

/// The next episode of [current]'s series: same series, the lowest part above it. Null when [current]
/// is not in a series or is its last episode so far.
StorySummary? nextEpisode(List<StorySummary> stories, StorySummary current) {
  final series = current.seriesId, part = current.part;
  if (series == null || part == null) return null;
  StorySummary? best;
  for (final s in stories) {
    final p = s.part;
    if (s.seriesId != series || p == null || p <= part || s.id == current.id) continue;
    if (best == null || p < best.part!) best = s;
  }
  return best;
}
