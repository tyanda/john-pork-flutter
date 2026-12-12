import 'package:flutter/foundation.dart';

/// Platform-independent contract for text-to-speech engines.
abstract interface class SpeechEngine {
  Future<void> initialize();
  Future<void> setPitch(double pitch);
  Future<void> setSpeechRate(double rate);
  Future<void> setLanguage(String language);
  Future<void> speak(String text);
  Future<void> stop();
}

/// Serializes utterances and invalidates queued work when speech is stopped.
class CallSpeechService {
  CallSpeechService({required SpeechEngine engine}) : _engine = engine {
    _initialization = _initialize();
  }

  final SpeechEngine _engine;
  late final Future<void> _initialization;

  Future<void> _queue = Future<void>.value();
  int _requestId = 0;
  bool _enabled = true;
  bool _initialized = false;
  bool _disposed = false;

  bool get isEnabled => _enabled;
  bool get isDisposed => _disposed;

  Future<void> _initialize() async {
    try {
      await _engine.initialize();
      _initialized = true;
    } catch (error, stackTrace) {
      debugPrint('TTS initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  bool _isCurrent(int requestId) =>
      !_disposed && _enabled && requestId == _requestId;

  Future<void> speak(String text, {bool scary = false}) {
    if (!_isCurrent(_requestId) || text.trim().isEmpty) {
      return Future<void>.value();
    }

    final requestId = ++_requestId;
    final operation = _queue.then((_) async {
      await _initialization;
      if (!_isCurrent(requestId) || !_initialized) return;

      try {
        await _engine.setPitch(scary ? 0.5 : 0.7);
        if (!_isCurrent(requestId)) return;
        await _engine.setSpeechRate(scary ? 0.75 : 0.9);
        if (!_isCurrent(requestId)) return;
        await _engine.setLanguage('ru-RU');
        if (!_isCurrent(requestId)) return;
        await _engine.speak(text);
      } catch (error, stackTrace) {
        debugPrint('TTS operation failed: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    });
    _queue = operation.catchError((Object error, StackTrace stackTrace) {
      debugPrint('TTS queue failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    });
    return _queue;
  }

  /// Disabling voice cancels queued utterances and interrupts current speech.
  Future<void> setEnabled(bool enabled) async {
    if (_disposed || _enabled == enabled) return;
    _enabled = enabled;
    if (!enabled) await stop();
  }

  /// Invalidates all queued utterances before asking the platform to stop.
  Future<void> stop() async {
    _requestId++;
    await _initialization;
    if (!_initialized) return;
    try {
      await _engine.stop();
    } catch (error, stackTrace) {
      debugPrint('TTS stop failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _enabled = false;
    await stop();
  }
}
