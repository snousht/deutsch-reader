import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../core/models/story.dart';
import 'audio_service.dart';

/// The phone's own German voice (flutter_tts), used when a story has no recording.
class TtsAudioService extends AudioService {
  TtsAudioService({FlutterTts? tts}) : _injected = tts;

  final FlutterTts? _injected;
  FlutterTts? _tts;
  bool _ready = false;
  Future<bool>? _initFuture;
  Completer<SpeakResult>? _pending;
  DateTime? _lastStop;

  /// flutter_tts Android speech rate 0.5 is normal speed.
  static const double normalRate = 0.5;

  /// Map the learner-facing multiplier (0.6-1.2) to the engine rate.
  static double rateForSpeed(double speed) => (normalRate * speed.clamp(0.6, 1.2)).toDouble();

  /// Anything a German voice can say: letters (with umlauts and ß) and digits.
  static final RegExp _speakable = RegExp(r'[\p{L}\p{N}]', unicode: true);

  /// True when [text] has something a voice can actually say (not just punctuation). Engines
  /// may never call back for punctuation-only input, which would stall playback.
  static bool hasSpeech(String text) => _speakable.hasMatch(text);

  /// A sentence's text as the voice reads it: the German sentence itself.
  static String sentenceText(Sentence s) => s.de.isNotEmpty ? s.de : textFromTokens(s.tokens);

  static String textFromTokens(Iterable<Token> tokens) => tokens.map((t) => t.w).join();

  /// Pick a German voice from `getVoices` output: prefer de-DE, then any de locale.
  /// Returns null when none exists.
  static Map<String, String>? pickGermanVoice(List<dynamic> voices) {
    Map<String, String>? any;
    for (final v in voices) {
      if (v is! Map) continue;
      final locale = '${v['locale'] ?? ''}'.toLowerCase().replaceAll('_', '-');
      final name = '${v['name'] ?? ''}'.toLowerCase();
      final isDe = locale.startsWith('de') || name.startsWith('de-');
      if (!isDe) continue;
      final m = {'name': '${v['name']}', 'locale': '${v['locale']}'};
      if (locale == 'de-de') return m;
      any ??= m;
    }
    return any;
  }

  @override
  bool get available => _ready;

  @override
  Future<bool> init() async {
    final f = _initFuture ??= _init();
    final ok = await f;
    // A failed probe is retried next time (the learner may have installed a voice since).
    if (!ok && identical(_initFuture, f)) _initFuture = null;
    return ok;
  }

  Future<bool> _init() async {
    try {
      final tts = _tts = _injected ?? FlutterTts();
      tts.setCompletionHandler(() => _finish(SpeakResult.completed));
      tts.setCancelHandler(() {
        // Our own stop() already resolved the pending speak; its platform callback can arrive
        // late and must not cancel the next sentence.
        final recent = _lastStop != null && DateTime.now().difference(_lastStop!) < const Duration(milliseconds: 600);
        if (!recent) _finish(SpeakResult.stopped);
      });
      tts.setErrorHandler((_) => _finish(SpeakResult.error));
      var ok = _isOk(await tts.isLanguageAvailable('de-DE'));
      if (ok) {
        ok = _isOk(await tts.setLanguage('de-DE'));
      }
      if (!ok) {
        final voices = await tts.getVoices;
        final v = voices is List ? pickGermanVoice(voices) : null;
        if (v != null) {
          await tts.setVoice(v);
          ok = true;
        }
      }
      return _ready = ok;
    } catch (e) {
      debugPrint('TTS init failed: $e');
      return _ready = false;
    }
  }

  static bool _isOk(dynamic r) => r == true || r == 1;

  void _finish(SpeakResult r) {
    final c = _pending;
    _pending = null;
    if (c != null && !c.isCompleted) c.complete(r);
  }

  @override
  Future<SpeakResult> speak(String text, {double speed = 1.0}) async {
    if (!hasSpeech(text)) return SpeakResult.completed;
    if (!await init()) return SpeakResult.error;
    final tts = _tts!;
    _finish(SpeakResult.stopped); // supersede anything still pending
    final c = _pending = Completer<SpeakResult>();
    try {
      await tts.setSpeechRate(rateForSpeed(speed));
      final r = await tts.speak(text);
      if (r == 0) _finish(SpeakResult.error);
    } catch (e) {
      debugPrint('TTS speak failed: $e');
      _finish(SpeakResult.error);
    }
    // Safety net: some engines never call back. Roughly 0.3 s per letter at 0.6x is generous.
    final limit = Duration(milliseconds: 8000 + (text.length * 300 / speed.clamp(0.6, 1.2)).round());
    return c.future.timeout(limit, onTimeout: () {
      if (identical(_pending, c)) {
        _pending = null;
        _lastStop = DateTime.now();
        unawaited(tts.stop().then<void>((_) {}, onError: (_) {}));
      }
      return SpeakResult.error;
    });
  }

  @override
  Future<void> stop() async {
    _lastStop = DateTime.now();
    _finish(SpeakResult.stopped);
    try {
      await _tts?.stop();
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    await stop();
  }
}
