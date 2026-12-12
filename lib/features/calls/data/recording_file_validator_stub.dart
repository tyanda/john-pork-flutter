/// Fallback implementation for platforms without a specialized validator.
Future<bool> isRecordingFileValid(String path) async => path.trim().isNotEmpty;

/// No-op for platforms without browser-managed object URLs.
Future<void> releaseRecordingFile(String path) async {}
