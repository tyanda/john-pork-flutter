import 'package:cross_file/cross_file.dart';
import 'package:web/web.dart' as web;

import 'recording_wave_validator.dart';

/// Reads the browser-managed Blob and validates the WAV header and payload.
Future<bool> isRecordingFileValid(String path) async {
  if (!path.startsWith('blob:')) return false;
  try {
    final bytes = await XFile(path).readAsBytes();
    return isValidWaveRecordingBytes(bytes);
  } catch (_) {
    return false;
  }
}

/// Releases the browser object URL when the recording is no longer accessible.
Future<void> releaseRecordingFile(String path) async {
  if (path.startsWith('blob:')) {
    web.URL.revokeObjectURL(path);
  }
}
