import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:john_pork_call/features/calls/application/camera_operation_queue.dart';

void main() {
  group('CameraOperationQueue', () {
    test('executes camera operations in enqueue order', () async {
      final queue = CameraOperationQueue();
      final events = <String>[];
      final gate = Completer<void>();

      final first = queue.enqueue(() async {
        events.add('first-start');
        await gate.future;
        events.add('first-end');
      });
      final second = queue.enqueue(() async {
        events.add('second');
      });

      await Future<void>.delayed(Duration.zero);
      expect(events, ['first-start']);

      gate.complete();
      await Future.wait([first, second]);

      expect(events, ['first-start', 'first-end', 'second']);
    });

    test('a failed operation does not block later camera commands', () async {
      final queue = CameraOperationQueue();
      final events = <String>[];

      final failed = queue.enqueue(() async {
        events.add('failed');
        throw StateError('camera pause failed');
      });
      final next = queue.enqueue(() async {
        events.add('next');
      });

      await expectLater(failed, throwsA(isA<StateError>()));
      await next;

      expect(events, ['failed', 'next']);
    });

    test('waitUntilIdle waits for all previously queued operations', () async {
      final queue = CameraOperationQueue();
      final gate = Completer<void>();
      var completed = false;

      queue.enqueue(() async {
        await gate.future;
        completed = true;
      });
      final barrier = queue.waitUntilIdle();

      await Future<void>.delayed(Duration.zero);
      expect(completed, isFalse);

      gate.complete();
      await barrier;
      expect(completed, isTrue);
    });
  });
}
