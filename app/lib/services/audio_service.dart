/// The phone voice behind read-aloud when a story has no recording (`TtsAudioService`). Speed
/// 0.6-1.2x. Optional and never on the critical reading path.
enum SpeakResult { completed, stopped, error }

abstract class AudioService {
  /// Prepare the engine. Returns false when no usable German voice exists (or the engine
  /// cannot start); callers then show a quiet disabled state. Safe to call repeatedly.
  Future<bool> init() async => true;

  /// True once [init] has succeeded.
  bool get available => true;

  /// Speak [text] (German) and complete when it has finished, been stopped or failed.
  /// [speed] is a multiplier, 0.6-1.2, where 1.0 is the engine's normal rate.
  Future<SpeakResult> speak(String text, {double speed = 1.0});

  /// Cut off whatever is being spoken. Any pending [speak] completes with [SpeakResult.stopped].
  Future<void> stop();

  /// Release the engine. [stop] first.
  Future<void> dispose() async {}

  /// Cloud-audio entry point (pipeline-generated clips, later phase). On-device TTS does not
  /// support it; the controller speaks sentence text via [speak] instead.
  Future<void> playSentence(String storyId, int paragraph, int sentence, {double speed = 1.0}) async {}
}
