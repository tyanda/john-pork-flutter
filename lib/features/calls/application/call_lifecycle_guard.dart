/// Tracks asynchronous work across app pause/resume boundaries.
///
/// A token captured before a pause becomes stale. Callers must check
/// [isCurrent] after every awaited operation before touching plugins or UI.
class CallLifecycleGuard {
  int _generation = 0;
  bool _isPaused = false;

  int get generation => _generation;
  bool get isPaused => _isPaused;

  int pause() {
    _isPaused = true;
    return ++_generation;
  }

  int resume() {
    _isPaused = false;
    return _generation;
  }

  /// Invalidates all in-flight work and keeps the guard closed for the owner
  /// that is detaching or being disposed.
  int invalidate() {
    _isPaused = true;
    return ++_generation;
  }

  bool isCurrent(int generation) =>
      !_isPaused && generation == _generation;
}
