import 'package:deutsch_reader/core/data/learner_store.dart';
import 'package:deutsch_reader/core/data/reading_timer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('ReadingTimer', () {
    late DateTime now;
    late List<(DateTime, int)> saved;
    ReadingTimer timer() => ReadingTimer(save: (at, s) async => saved.add((at, s)), clock: () => now);

    setUp(() {
      now = DateTime(2026, 12, 10, 20);
      saved = [];
    });

    test('counts the time between scrolls and taps, saved on pause', () {
      final t = timer()..start();
      now = now.add(const Duration(seconds: 20));
      t.touch();
      now = now.add(const Duration(seconds: 5));
      t.pause();
      expect(saved, [(now, 25)]);
      expect(t.running, isFalse);
    });

    test('stops counting after 2 minutes with no scroll or tap', () {
      final t = timer()..start();
      now = now.add(const Duration(minutes: 10));
      t.touch();
      t.pause();
      expect(saved.single.$2, 120);
    });

    test('saves every 30 seconds while reading, keeping part-seconds for later', () {
      final t = timer()..start();
      for (var i = 0; i < 4; i++) {
        now = now.add(const Duration(milliseconds: 10500));
        t.touch();
      }
      // 31.5 s at the third touch: 31 saved, 0.5 kept. The fourth adds 10.5 s, below the threshold.
      expect(saved.map((e) => e.$2), [31]);
      t.pause();
      expect(saved.map((e) => e.$2), [31, 11]);
    });

    test('nothing counts while paused (the app in the background)', () {
      final t = timer()..start();
      now = now.add(const Duration(seconds: 10));
      t.pause();
      now = now.add(const Duration(minutes: 30));
      t.pause();
      t.start();
      now = now.add(const Duration(seconds: 15));
      t.pause();
      expect(saved.map((e) => e.$2), [10, 15]);
    });
  });

  group('reading time in the learner store', () {
    tearDown(() => LearnerStore.clock = DateTime.now);

    test('adds seconds per day and sums this week from Monday', () async {
      SharedPreferences.setMockInitialValues({});
      final s = await LearnerStore.load();
      LearnerStore.clock = () => DateTime(2026, 12, 10, 21); // a Thursday
      await s.addReadingTime(DateTime(2026, 12, 7, 9), 300); // Monday
      await s.addReadingTime(DateTime(2026, 12, 10, 20), 90);
      await s.addReadingTime(DateTime(2026, 12, 10, 21), 45);
      await s.addReadingTime(DateTime(2026, 12, 6, 9), 600); // last Sunday
      await s.addReadingTime(DateTime(2026, 12, 10, 21), 0);
      expect(s.readingSeconds, {'2026-12-07': 300, '2026-12-10': 135, '2026-12-06': 600});
      expect(s.minutesThisWeek, 7); // 435 seconds
    });
  });
}
