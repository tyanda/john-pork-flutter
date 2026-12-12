import 'recording_file_validator_stub.dart'
    if (dart.library.io) 'recording_file_validator_io.dart'
    if (dart.library.js_interop) 'recording_file_validator_web.dart' as platform;

/// Validates a completed recording without importing dart:io on Web.
Future<bool> isRecordingFileValid(String path) =>
    platform.isRecordingFileValid(path);

/// Releases a platform-owned recording resource when it is no longer needed.
/// Native recordings are temporary files and are intentionally retained.
Future<void> releaseRecordingFile(String path) =>
    platform.releaseRecordingFile(path);
