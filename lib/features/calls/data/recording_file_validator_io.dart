import 'dart:io';

/// A native recording is valid only when the file exists and contains data.
Future<bool> isRecordingFileValid(String path) async {
  if (path.trim().isEmpty) return false;
  try {
    final file = File(path);
    return await file.exists() && await file.length() > 0;
  } on FileSystemException {
    return false;
  }
}

/// Native recordings are real temporary files, not object URLs.
Future<void> releaseRecordingFile(String path) async {}
