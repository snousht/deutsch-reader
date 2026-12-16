import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/data/learner_store.dart';
import '../../core/models/story.dart';
import '../../core/theme/theme.dart';
import '../../services/audio_service.dart';
import '../../services/story_audio.dart';
import '../../services/tts_audio_service.dart';

/// CONTRACT (owned by the audio work group): compact play/pause + speed control shown at the
/// bottom of the reader. [activeSentence] notifies the reader which sentence to highlight as
/// "p:s" (null when idle). [onSentenceTap] style playback is exposed via [AudioBarController].
///
/// A story with a recording (a neural voice, made on the PC and shipped with the app) plays that mp3 and
/// highlights from its timings; otherwise, and whenever that fails, the phone's own voice reads
/// sentence by sentence (flutter_tts).
class AudioBarController extends ChangeNotifier {
  AudioBarController(
      {AudioService? service,
      double speed = 1.0,
      this.onSpeedChanged,
      this.loader,
      StoryAudioPlayer Function()? playerFactory})
      : _service = service,
        _ownsService = service == null,
        _playerFactory = playerFactory,
        _speed = _nearest(speed);

  /// Finds the story's neural audio. Null: phone voice only.
  final StoryAudioLoader? loader;
  final StoryAudioPlayer Function()? _playerFactory;
  StoryAudioPlayer? _player;
  bool _opened = false;
  LoadedStoryAudio? _neural;
  String? _neuralFor;
  List<String> _keys = const [];
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<void>? _doneSub;
  int? _endMs, _seekMs;

  /// True when this story plays its recording.
  bool get neural => _neural != null;

  /// "Katja" or "Conrad" for the recording's voice; null with the phone voice.
  String? get voiceName {
    final v = _neural?.audio.voice ?? '';
    final m = RegExp(r'de-DE-([A-Za-z]+)Neural').firstMatch(v);
    return m?.group(1) ?? (_neural == null ? null : 'neural voice');
  }

  static const speeds = [0.6, 0.8, 1.0, 1.2];

  AudioService? _service;
  final bool _ownsService;
  AudioService get _svc => _service ??= TtsAudioService();

  /// Called with the new multiplier when the learner changes speed (persist it here).
  Future<void> Function(double speed)? onSpeedChanged;

  String? activeSentence;

  double _speed;
  double get speed => _speed;

  bool _playing = false;
  bool get playing => _playing;
  bool _paused = false;
  bool get paused => _paused;
  bool _unavailable = false;

  /// True when no German voice is installed and the story has no recording; the bar shows a quiet
  /// disabled state.
  bool get unavailable => _unavailable && _neural == null;
  bool _failed = false;

  /// True after a playback error (engine hiccup); cleared on the next play.
  bool get failed => _failed;

  Story? _story;
  int _p = 0, _s = 0;
  int _gen = 0;
  bool _disposed = false;
  bool _single = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  static double _nearest(double v) {
    var best = speeds.first;
    for (final s in speeds) {
      if ((s - v).abs() < (best - v).abs()) best = s;
    }
    return best;
  }

  /// Probe the engine so the bar can show its disabled state up front, and look for [story]'s
  /// recording. Never throws.
  Future<void> prepare([Story? story]) async {
    await _initOk();
    _notify();
    final l = loader;
    if (story == null || l == null || _neuralFor == story.id) return;
    _neuralFor = story.id;
    LoadedStoryAudio? a;
    try {
      a = await l.load(story);
    } catch (_) {}
    if (_disposed || a == null || _neuralFor != story.id) return;
    _neural = a;
    _keys = [
      for (var i = 0; i < story.paragraphs.length; i++)
        for (var j = 0; j < story.paragraphs[i].length; j++) '$i:$j'
    ];
    _notify();
  }

  /// 1-based position of the active sentence in [story] and the total, or null when idle.
  (int, int)? progress(Story story) {
    final a = activeSentence;
    if (a == null) return null;
    final parts = a.split(':');
    if (parts.length != 2) return null;
    final p = int.tryParse(parts[0]), s = int.tryParse(parts[1]);
    if (p == null || s == null) return null;
    var n = 0, idx = 0;
    for (var i = 0; i < story.paragraphs.length; i++) {
      for (var j = 0; j < story.paragraphs[i].length; j++) {
        n++;
        if (i == p && j == s) idx = n;
      }
    }
    if (idx == 0) return null; // activeSentence belongs to a different story
    return (idx, n);
  }

  /// Play/pause toggle: pause if playing, resume if paused, otherwise start from the top.
  Future<void> toggle(Story story) {
    if (_playing) return pause();
    if (_paused && identical(_story, story)) return _run(story, _p, _s, single: _single);
    return playStory(story);
  }

  /// Speak one sentence (paragraph p, sentence s), then stop. For tap-to-hear.
  Future<void> playSentence(Story story, int p, int s) => _run(story, p, s, single: true);

  /// Play the whole story sequentially from sentence (p, s).
  Future<void> playStory(Story story, {int p = 0, int s = 0}) => _run(story, p, s, single: false);

  Future<void> _run(Story story, int p, int s, {required bool single}) async {
    final gen = ++_gen;
    // Set state before any await so a quick second tap sees "playing" and pauses.
    _story = story;
    _single = single;
    _failed = false;
    _paused = false;
    _playing = true;
    _notify();
    if (_neural != null && _neuralFor == story.id) {
      if (await _runNeural(story, p, s, single, gen)) return;
      _dropNeural(); // the recording would not play: the phone voice takes over for this story
      if (_disposed || gen != _gen) return;
    }
    try {
      await _svc.stop();
    } catch (_) {}
    if (_disposed || gen != _gen) return;
    if (!await _initOk()) {
      if (gen == _gen) _idle();
      return;
    }
    var pi = p, si = s;
    while (!_disposed && gen == _gen && pi < story.paragraphs.length) {
      final para = story.paragraphs[pi];
      if (si >= para.length) {
        pi++;
        si = 0;
        continue;
      }
      _p = pi;
      _s = si;
      final text = TtsAudioService.sentenceText(para[si]);
      if (TtsAudioService.hasSpeech(text)) {
        activeSentence = '$pi:$si';
        _notify();
        SpeakResult r;
        try {
          r = await _svc.speak(text, speed: _speed);
        } catch (_) {
          r = SpeakResult.error;
        }
        if (_disposed || gen != _gen) return; // superseded by pause/stop/speed change
        if (r == SpeakResult.error) {
          _failed = true;
          _idle();
          return;
        }
        if (r == SpeakResult.stopped) {
          _idle();
          return;
        }
      }
      if (single) break;
      si++;
    }
    if (gen == _gen) _idle();
  }

  /// Plays the recording from sentence (p, s). False when it cannot play (the caller falls back).
  Future<bool> _runNeural(Story story, int p, int s, bool single, int gen) async {
    final t = _neural!.audio.timings;
    var i = _keys.indexOf('$p:$s');
    if (i < 0) return false;
    if (!single) {
      while (i < t.length && t[i].$1 == t[i].$2) {
        i++; // nothing to say in this sentence
      }
    }
    if (i >= t.length || t[i].$1 == t[i].$2) {
      if (gen == _gen) _idle();
      return true;
    }
    try {
      final pl = _player ??= (_playerFactory ?? JustAudioStoryPlayer.new)();
      if (!_opened) {
        await pl.open(_neural!.path);
        _opened = true;
        _posSub = pl.positions.listen(_onPosition);
        _doneSub = pl.completed.listen((_) => _onDone());
      }
      if (_disposed || gen != _gen) return true;
      await pl.setSpeed(_speed);
      await pl.seek(Duration(milliseconds: t[i].$1));
      if (_disposed || gen != _gen) return true;
      _endMs = single ? t[i].$2 : null;
      _seekMs = t[i].$1;
      _setActive(i);
      await pl.play();
      return true;
    } catch (_) {
      return false;
    }
  }

  void _dropNeural() {
    _neural = null;
    unawaited(_releasePlayer());
  }

  Future<void> _releasePlayer() async {
    final pl = _player;
    _player = null;
    _opened = false;
    await _posSub?.cancel();
    await _doneSub?.cancel();
    _posSub = null;
    _doneSub = null;
    if (pl != null) {
      try {
        await pl.dispose();
      } catch (_) {}
    }
  }

  void _onPosition(Duration d) {
    if (!_playing || _neural == null) return;
    final ms = d.inMilliseconds;
    final want = _seekMs;
    if (want != null) {
      if (ms < want - 250 || ms > want + 1500) return; // a position from before the seek
      _seekMs = null;
    }
    final end = _endMs;
    if (end != null && ms >= end) {
      unawaited(_pausePlayer());
      _idle();
      return;
    }
    final t = _neural!.audio.timings;
    int? at;
    for (var i = 0; i < t.length; i++) {
      if (t[i].$1 == t[i].$2) continue;
      if (t[i].$1 <= ms) at = i;
    }
    if (at != null) _setActive(at);
  }

  void _onDone() {
    if (!_playing || _neural == null) return;
    unawaited(_pausePlayer());
    _idle();
  }

  Future<void> _pausePlayer() async {
    try {
      await _player?.pause();
    } catch (_) {}
  }

  void _setActive(int i) {
    final k = _keys[i];
    final parts = k.split(':');
    _p = int.parse(parts[0]);
    _s = int.parse(parts[1]);
    if (activeSentence != k) {
      activeSentence = k;
      _notify();
    }
  }

  Future<bool> _initOk() async {
    bool ok;
    try {
      ok = await _svc.init();
    } catch (_) {
      ok = false;
    }
    _unavailable = !ok;
    return ok;
  }

  void _idle() {
    _endMs = null;
    _seekMs = null;
    activeSentence = null;
    _playing = false;
    _paused = false;
    _story = null;
    _single = false;
    _notify();
  }

  /// Pause: stops the current sentence; resuming restarts that sentence.
  Future<void> pause() async {
    if (!_playing) return;
    _gen++;
    _playing = false;
    _paused = true;
    _notify();
    if (_neural != null) {
      await _pausePlayer();
      return;
    }
    try {
      await _svc.stop();
    } catch (_) {}
  }

  Future<void> stop() async {
    _gen++;
    _idle();
    await _pausePlayer();
    final s = _service;
    if (s != null) {
      try {
        await s.stop();
      } catch (_) {}
    }
  }

  /// Cycle 0.6 / 0.8 / 1.0 / 1.2 and persist. A sentence in progress restarts at the new speed.
  Future<void> cycleSpeed() async {
    final i = speeds.indexOf(_speed);
    await setSpeed(speeds[(i + 1) % speeds.length]);
  }

  /// Adopt the saved speed without notifying (safe to call during initState).
  void initSpeed(double v) => _speed = _nearest(v);

  Future<void> setSpeed(double v) async {
    _speed = _nearest(v);
    _notify();
    try {
      await onSpeedChanged?.call(_speed);
    } catch (_) {}
    // The recording changes speed as it plays (pitch kept).
    if (_neural != null && _player != null) {
      try {
        await _player!.setSpeed(_speed);
      } catch (_) {}
      return;
    }
    // Restart the sentence in progress at the new speed, keeping tap-to-hear single-sentence.
    // Not awaited: the call must return promptly, not when the whole story has finished.
    if (!_disposed && _playing && _story != null) {
      unawaited(_run(_story!, _p, _s, single: _single));
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _gen++;
    unawaited(_releasePlayer());
    final s = _service;
    if (s != null) {
      unawaited(_ownsService ? s.dispose() : s.stop());
    }
    super.dispose();
  }
}

const String kNoVoiceHint = 'No German voice found. In Android Settings, open Text-to-speech and add German.';

class AudioBar extends StatefulWidget {
  const AudioBar({super.key, required this.story, required this.controller});
  final Story story;
  final AudioBarController controller;

  @override
  State<AudioBar> createState() => _AudioBarState();
}

class _AudioBarState extends State<AudioBar> {
  @override
  void initState() {
    super.initState();
    // Sync speed with, and persist to, the learner profile when one is provided.
    LearnerStore? learner;
    try {
      learner = context.read<LearnerStore>();
    } catch (_) {}
    final c = widget.controller;
    if (learner != null && c.onSpeedChanged == null) {
      c.onSpeedChanged = learner.setTtsSpeed;
      c.initSpeed(learner.ttsSpeed);
    }
    unawaited(c.prepare(widget.story));
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final disabled = c.unavailable;
        final prog = c.progress(widget.story);
        final String label;
        if (disabled) {
          label = 'Audio unavailable';
        } else if (c.failed) {
          label = 'Audio stopped. Tap play to retry.';
        } else if (c.paused) {
          label = prog != null ? 'Paused at sentence ${prog.$1} of ${prog.$2}' : 'Paused';
        } else if (prog != null) {
          label = 'Sentence ${prog.$1} of ${prog.$2}';
        } else {
          label = c.voiceName != null ? 'Listen (${c.voiceName})' : 'Listen';
        }
        final bar = Material(
          color: cs.surfaceContainer,
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: Sizes.audioBar,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.x2),
                child: Row(children: [
                  IconButton(
                    key: const Key('audio-play'),
                    tooltip: disabled ? kNoVoiceHint : (c.playing ? 'Pause' : 'Play story'),
                    icon: Icon(c.playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                    onPressed: disabled ? null : () => c.toggle(widget.story),
                  ),
                  Expanded(
                    child: Text(label,
                        key: const Key('audio-label'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: disabled ? cs.onSurface.withValues(alpha: Tint.disabled) : cs.onSurfaceVariant)),
                  ),
                  if (c.playing || c.paused)
                    IconButton(
                      key: const Key('audio-stop'),
                      tooltip: 'Stop',
                      icon: const Icon(Icons.stop_rounded),
                      onPressed: () => c.stop(),
                    ),
                  ActionChip(
                    key: const Key('audio-speed'),
                    tooltip: disabled ? kNoVoiceHint : 'Speaking speed',
                    label: Text('${c.speed.toStringAsFixed(1)}×'),
                    onPressed: disabled ? null : () => c.cycleSpeed(),
                  ),
                ]),
              ),
            ),
          ),
        );
        return bar;
      },
    );
  }
}
