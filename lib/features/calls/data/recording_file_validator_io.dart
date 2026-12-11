import 'dart:io';

/// A recording is valid only when the output exists and contains data.
Future<bool> isRecordingFileValid(String path) async {
  if (path.trim().isEmpty) return false;
  try {
    final file = File(path);
    return await file.exists() && await file.length() > 0;
  } on FileSystemException {
    return false;
  }
}
