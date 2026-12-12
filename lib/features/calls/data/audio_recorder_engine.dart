import 'package:record/record.dart';

import '../application/call_recording_service.dart';

/// Platform adapter for the record package.
class AudioRecorderEngine implements RecordingEngine {
  AudioRecorderEngine({AudioRecorder? recorder})
      : _recorder = recorder ?? AudioRecorder();

  final AudioRecorder _recorder;
  bool _disposed = false;

  @override
  Future<void> start({
    required String path,
    required RecordingFormat format,
  }) async {
    if (_disposed) throw StateError('Audio recorder is already disposed');

    final config = format == RecordingFormat.wav
        ? const RecordConfig(encoder: AudioEncoder.wav)
        : const RecordConfig();
    await _recorder.start(config, path: path);
  }

  @override
  Future<String?> stop() => _recorder.stop();

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _recorder.dispose();
  }
}
