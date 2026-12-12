import 'dart:async';

/// Serializes async camera operations such as mobile preview pause/resume and
/// controller disposal. A failed operation does not poison the remaining queue.
class CameraOperationQueue {
  Future<void> _tail = Future<void>.value();

  Future<void> enqueue(Future<void> Function() operation) {
    final next = _tail.then((_) => operation());
    _tail = next.catchError((Object error, StackTrace stackTrace) {
      // The caller receives the original error; the internal tail recovers so
      // later lifecycle operations can still execute.
    });
    return next;
  }

  Future<void> waitUntilIdle() => _tail;
}
