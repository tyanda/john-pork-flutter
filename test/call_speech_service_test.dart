import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:john_pork_call/features/calls/application/call_speech_service.dart';

class FakeSpeechEngine implements SpeechEngine {
  final List<String> events = [];
  Completer<void>? speakGate;
  Completer<void>? stopGate;
  Completer<void>? initializedGate;
  bool failInitialization = false;

  @override
  Future<void> initialize() async {
    events.add('initialize');
    if (initializedGate != null) await initializedGate!.future;
    if (failInitialization) throw StateError('init failed');
  }

  @override
  Future<void> setPitch(double pitch) async {
    events.add('pitch:$pitch');
  }

  @override
  Future<void> setSpeechRate(double rate) async {
    events.add('rate:$rate');
  }

  @override
  Future<void> setLanguage(String language) async {
    events.add('language:$language');
  }

  @override
  Future<void> speak(String text) async {
    events.add('speak:$text');
    if (speakGate != null) await speakGate!.future;
  }

  @override
  Future<void> stop() async {
    events.add('stop');
    if (stopGate != null) await stopGate!.future;
  }
}

void main() {
  group('CallSpeechService', () {
    test('initializes the engine and applies normal speech settings', () async {
      final engine = FakeSpeechEngine();
      final service = CallSpeechService(engine: engine);

      await service.speak('Привет');

      expect(engine.events, containsAllInOrder([
        'initialize',
        'pitch:0.7',
        'rate:0.9',
        'language:ru-RU',
        'speak:Привет',
      ]));
      await service.dispose();
    });

    test('serializes utterances', () async {
      final engine = FakeSpeechEngine()
        ..speakGate = Completer<void>();
      final service = CallSpeechService(engine: engine);

      final first = service.speak('first');
      while (!engine.events.contains('speak:first')) {
        await Future<void>.delayed(Duration.zero);
      }
      final second = service.speak('second');
      await Future<void>.delayed(Duration.zero);

      expect(engine.events.where((event) => event.startsWith('speak:')),
          ['speak:first']);

      engine.speakGate!.complete();
      await Future.wait([first, second]);

      expect(engine.events.where((event) => event.startsWith('speak:')),
          ['speak:first', 'speak:second']);
      await service.dispose();
    });

    test('disabling voice stops current speech and skips queued utterances', () async {
      final engine = FakeSpeechEngine()
        ..speakGate = Completer<void>();
      final service = CallSpeechService(engine: engine);

      final first = service.speak('current');
      while (!engine.events.contains('speak:current')) {
        await Future<void>.delayed(Duration.zero);
      }
      final queued = service.speak('queued');

      await service.setEnabled(false);
      expect(engine.events, contains('stop'));

      engine.speakGate!.complete();
      await Future.wait([first, queued]);

      expect(engine.events.where((event) => event.startsWith('speak:')),
          ['speak:current']);
      expect(service.isEnabled, isFalse);
      await service.dispose();
    });

    test('new speech waits until an in-flight stop has completed', () async {
      final engine = FakeSpeechEngine()
        ..speakGate = Completer<void>()
        ..stopGate = Completer<void>();
      final service = CallSpeechService(engine: engine);

      final first = service.speak('current');
      while (!engine.events.contains('speak:current')) {
        await Future<void>.delayed(Duration.zero);
      }

      final stopping = service.stop();
      while (!engine.events.contains('stop')) {
        await Future<void>.delayed(Duration.zero);
      }
      final next = service.speak('next');

      engine.speakGate!.complete();
      await first;
      await Future<void>.delayed(Duration.zero);
      expect(engine.events.where((event) => event.startsWith('speak:')),
          ['speak:current']);

      engine.stopGate!.complete();
      await Future.wait([stopping, next]);
      expect(engine.events.where((event) => event.startsWith('speak:')),
          ['speak:current', 'speak:next']);
      await service.dispose();
    });

    test('stop invalidates a request still waiting for initialization', () async {
      final engine = FakeSpeechEngine()
        ..initializedGate = Completer<void>();
      final service = CallSpeechService(engine: engine);

      final pending = service.speak('must not speak');
      final stopping = service.stop();
      engine.initializedGate!.complete();

      await Future.wait([pending, stopping]);

      expect(engine.events.where((event) => event.startsWith('speak:')), isEmpty);
      expect(engine.events, contains('stop'));
      await service.dispose();
    });

    test('dispose rejects new utterances', () async {
      final engine = FakeSpeechEngine();
      final service = CallSpeechService(engine: engine);

      await service.dispose();
      await service.speak('after dispose');

      expect(engine.events.where((event) => event.startsWith('speak:')), isEmpty);
      expect(service.isDisposed, isTrue);
    });

    test('failed initialization does not attempt to speak', () async {
      final engine = FakeSpeechEngine()..failInitialization = true;
      final service = CallSpeechService(engine: engine);

      await service.speak('not available');

      expect(engine.events.where((event) => event.startsWith('speak:')), isEmpty);
      await service.dispose();
    });
  });
}
