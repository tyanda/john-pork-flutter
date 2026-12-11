import 'recording_file_validator_stub.dart'
    if (dart.library.io) 'recording_file_validator_io.dart' as platform;

/// Validates a completed recording without importing dart:io on Web.
Future<bool> isRecordingFileValid(String path) =>
    platform.isRecordingFileValid(path);
