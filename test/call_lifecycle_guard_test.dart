import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:john_pork_call/features/calls/application/call_lifecycle_guard.dart';

void main() {
  group('CallLifecycleGuard', () {
    test('starts active and accepts the current generation', () {
      final guard = CallLifecycleGuard();
      final generation = guard.generation;

      expect(guard.isPaused, isFalse);
      expect(guard.isCurrent(generation), isTrue);
    });

    test('pause invalidates work captured before the pause', () {
      final guard = CallLifecycleGuard();
      final oldGeneration = guard.generation;

      guard.pause();

      expect(guard.isPaused, isTrue);
      expect(guard.generation, oldGeneration + 1);
      expect(guard.isCurrent(oldGeneration), isFalse);
    });

    test('a second pause invalidates a pending resume continuation', () async {
      final guard = CallLifecycleGuard();
      guard.pause();
      final resumeGeneration = guard.resume();
      final pendingOperation = Completer<void>();

      final continuation = () async {
        await pendingOperation.future;
        return guard.isCurrent(resumeGeneration);
      }();

      guard.pause();
      pendingOperation.complete();

      expect(await continuation, isFalse);
    });

    test('resume accepts the current generation after a pause', () {
      final guard = CallLifecycleGuard();
      guard.pause();
      final resumeGeneration = guard.resume();

      expect(guard.isPaused, isFalse);
      expect(guard.isCurrent(resumeGeneration), isTrue);
    });

    test('dispose invalidation rejects later continuations', () {
      final guard = CallLifecycleGuard();
      final generation = guard.generation;

      guard.invalidate();

      expect(guard.isPaused, isTrue);
      expect(guard.isCurrent(generation), isFalse);
    });
  });
}
