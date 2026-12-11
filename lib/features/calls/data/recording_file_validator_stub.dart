/// Web recording paths are browser-managed URLs, not local filesystem paths.
/// A non-empty path is the strongest portable check exposed by record on Web.
Future<bool> isRecordingFileValid(String path) async => path.trim().isNotEmpty;
