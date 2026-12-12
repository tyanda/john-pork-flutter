import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:john_pork_call/features/calls/application/call_recording_service.dart';

class FakeRecordingEngine implements RecordingEngine {
  final List<String> events = [];
  Completer<void>? startGate;
  Completer<void>? stopGate;
  bool failStart = false;
  int startCount = 0;
  int stopCount = 0;
  int disposeCount = 0;

  @override
  Future<void> start({
    required String path,
    required RecordingFormat format,
  }) async {
    startCount++;
    events.add('start:$path:$format');
    if (startGate != null) await startGate!.future;
    if (failStart) throw StateError('start failed');
  }

  @override
  Future<String?> stop() async {
    stopCount++;
    events.add('stop');
    if (stopGate != null) await stopGate!.future;
    return 'recording-output';
  }

  @override
  Future<void> dispose() async {
    disposeCount++;
    events.add('dispose');
  }
}

void main() {
  group('CallRecordingService', () {
    test('starts and stops exactly once', () async {
      final engine = FakeRecordingEngine();
      final service = CallRecordingService(engine: engine);

      final started = await service.start(
        path: 'recording.m4a',
        format: RecordingFormat.native,
        canContinue: () => true,
      );

      expect(started, isTrue);
      expect(service.isRecording, isTrue);
      expect(await service.stop(), 'recording-output');
      expect(service.isRecording, isFalse);
      expect(engine.startCount, 1);
      expect(engine.stopCount, 1);
      await service.dispose();
    });

    test('cancelling a pending start stops it instead of activating it', () async {
      final engine = FakeRecordingEngine()..startGate = Completer<void>();
      final service = CallRecordingService(engine: engine);

      final start = service.start(
        path: 'pending.wav',
        format: RecordingFormat.wav,
        canContinue: () => true,
      );
      expect(service.isStarting, isTrue);

      service.cancelPendingStart();
      engine.startGate!.complete();

      expect(await start, isFalse);
      expect(service.isRecording, isFalse);
      expect(engine.stopCount, 1);
      await service.dispose();
    });

    test('stop waits for an in-flight start and prevents recording from leaking', () async {
      final engine = FakeRecordingEngine()..startGate = Completer<void>();
      final service = CallRecordingService(engine: engine);

      final start = service.start(
        path: 'pending.m4a',
        format: RecordingFormat.native,
        canContinue: () => true,
      );
      final stop = service.stop();
      engine.startGate!.complete();

      expect(await start, isFalse);
      expect(await stop, isNull);
      expect(service.isRecording, isFalse);
      expect(engine.stopCount, 1);
    });

    test('dispose waits for an in-flight start before disposing the engine', () async {
      final engine = FakeRecordingEngine()..startGate = Completer<void>();
      final service = CallRecordingService(engine: engine);

      final start = service.start(
        path: 'pending.wav',
        format: RecordingFormat.wav,
        canContinue: () => true,
      );
      final disposal = service.dispose();
      engine.startGate!.complete();

      expect(await start, isFalse);
      await disposal;
      expect(engine.events, ['start:pending.wav:RecordingFormat.wav', 'stop', 'dispose']);
      expect(service.isDisposed, isTrue);
      expect(engine.disposeCount, 1);
    });

    test('a rejected start is cleaned up and propagated', () async {
      final engine = FakeRecordingEngine()..failStart = true;
      final service = CallRecordingService(engine: engine);

      await expectLater(
        service.start(
          path: 'failed.m4a',
          format: RecordingFormat.native,
          canContinue: () => true,
        ),
        throwsA(isA<StateError>()),
      );

      expect(service.isRecording, isFalse);
      expect(engine.stopCount, 1);
      await service.dispose();
    });

    test('duplicate starts are rejected while the first is pending', () async {
      final engine = FakeRecordingEngine()..startGate = Completer<void>();
      final service = CallRecordingService(engine: engine);

      final first = service.start(
        path: 'first.wav',
        format: RecordingFormat.wav,
        canContinue: () => true,
      );
      final second = await service.start(
        path: 'second.wav',
        format: RecordingFormat.wav,
        canContinue: () => true,
      );

      expect(second, isFalse);
      expect(engine.startCount, 1);
      engine.startGate!.complete();
      expect(await first, isTrue);
      await service.dispose();
    });
  });
}
