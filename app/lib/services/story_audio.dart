import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart' as ja;
import 'package:path_provider/path_provider.dart';

import '../core/models/story.dart';

/// A story's recorded read-aloud, ready to play from a file on the phone.
class LoadedStoryAudio {
  LoadedStoryAudio({required this.path, required this.audio});
  final String path;
  final StoryAudio audio;
}

/// Finds a story's recorded read-aloud. The mp3 ships with the app (`audio.url` is its asset
/// path, made on the PC by scripts/make_audio.py); it is copied once to
/// `<documents>/story_audio/` so the player can open it as a file. Returns null whenever the story
/// has no usable recording: the reader then uses the phone voice.
class StoryAudioLoader {
  StoryAudioLoader({AssetBundle? bundle, Future<Directory> Function()? directoryProvider})
      : _bundle = bundle,
        _dir = directoryProvider ?? getApplicationDocumentsDirectory;

  final AssetBundle? _bundle;
  final Future<Directory> Function() _dir;

  static bool _safeId(String id) => RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(id);

  Future<LoadedStoryAudio?> load(Story story) async {
    final audio = story.audio;
    if (audio == null || !_safeId(story.id) || !_fits(audio, story)) return null;
    try {
      final root = await _dir();
      final d = Directory('${root.path}${Platform.pathSeparator}story_audio');
      if (!await d.exists()) await d.create(recursive: true);
      // The version is in the name, so an app update with a new recording replaces the old copy.
      final mp3 = File('${d.path}${Platform.pathSeparator}${story.id}-v${story.version}.mp3');
      if (!await mp3.exists()) {
        final data = await (_bundle ?? rootBundle).load(audio.url);
        if (data.lengthInBytes < 64) return null;
        final tmp = File('${mp3.path}.tmp');
        await tmp.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), flush: true);
        await tmp.rename(mp3.path);
      }
      return LoadedStoryAudio(path: mp3.path, audio: audio);
    } catch (_) {
      return null; // no recording this time: the phone voice reads instead
    }
  }

  /// One span per sentence, or the audio does not belong to this version of the story.
  static bool _fits(StoryAudio a, Story s) => a.timings.length == s.paragraphs.fold<int>(0, (n, p) => n + p.length);
}

/// Plays one story mp3. An interface, so tests can drive positions without a platform player.
abstract class StoryAudioPlayer {
  Future<void> open(String path);
  Future<void> seek(Duration at);

  /// Starts playing and returns at once.
  Future<void> play();
  Future<void> pause();

  /// 0.6 to 1.2; the pitch stays the same.
  Future<void> setSpeed(double speed);
  Stream<Duration> get positions;

  /// Fires when playback reaches the end of the file.
  Stream<void> get completed;
  Future<void> dispose();
}

/// just_audio (ExoPlayer on Android). Plays only while the reader is open: no background service,
/// so no new Android permission.
class JustAudioStoryPlayer implements StoryAudioPlayer {
  final _p = ja.AudioPlayer();

  @override
  Future<void> open(String path) async {
    await _p.setFilePath(path);
  }

  @override
  Future<void> seek(Duration at) => _p.seek(at);

  @override
  Future<void> play() async {
    unawaited(_p.play().catchError((Object _) {}));
  }

  @override
  Future<void> pause() => _p.pause();

  @override
  Future<void> setSpeed(double speed) => _p.setSpeed(speed);

  @override
  Stream<Duration> get positions => _p.createPositionStream(
      steps: 1000, minPeriod: const Duration(milliseconds: 40), maxPeriod: const Duration(milliseconds: 100));

  @override
  Stream<void> get completed =>
      _p.processingStateStream.where((s) => s == ja.ProcessingState.completed).map((_) {});

  @override
  Future<void> dispose() => _p.dispose();
}
