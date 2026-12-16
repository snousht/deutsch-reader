/// Counts reading time (decision 12 in docs/NEXT-PLAN.md): it runs while the reader is open and
/// stops counting after [idle] with no scroll or tap. Nothing runs between events: each touch adds
/// the time since the last one, capped at [idle], so a phone left on the table adds at most
/// [idle]. Time is handed to [save] in whole seconds, at most every [flushEvery] and on [pause].
class ReadingTimer {
  ReadingTimer({
    required this.save,
    DateTime Function()? clock,
    this.idle = const Duration(minutes: 2),
    this.flushEvery = const Duration(seconds: 30),
  }) : _clock = clock ?? DateTime.now;

  /// Adds [seconds] to the local day of [at].
  final Future<void> Function(DateTime at, int seconds) save;
  final DateTime Function() _clock;
  final Duration idle, flushEvery;

  DateTime? _last;
  DateTime? _pendingAt;
  Duration _pending = Duration.zero;

  bool get running => _last != null;

  /// The reader opened, or the app came back to the front.
  void start() => _last ??= _clock();

  /// A scroll or tap.
  void touch() {
    final now = _clock();
    if (_last == null) {
      _last = now;
      return;
    }
    _credit(now);
    _last = now;
    if (_pending >= flushEvery) flush();
  }

  /// The reader closed, or the app went to the background.
  void pause() {
    if (_last == null) return;
    _credit(_clock());
    _last = null;
    flush();
  }

  void _credit(DateTime now) {
    var gap = now.difference(_last!);
    if (gap.isNegative) return;
    if (gap > idle) gap = idle;
    _pending += gap;
    _pendingAt = now;
  }

  /// Saves the whole seconds counted so far; the part-second waits for the next save.
  Future<void> flush() async {
    final s = _pending.inSeconds;
    if (s <= 0) return;
    _pending -= Duration(seconds: s);
    await save(_pendingAt!, s);
  }
}
