import 'dart:async';

import 'package:flutter/foundation.dart';

enum RecordingFormat { native, wav }

/// Platform-independent recording engine contract.
abstract interface class RecordingEngine {
  Future<void> start({
    required String path,
    required RecordingFormat format,
  });

  Future<String?> stop();

  Future<void> dispose();
}

/// Owns the recorder lifecycle and serializes start, stop, and disposal.
class CallRecordingService {
  CallRecordingService({required this.engine});

  final RecordingEngine engine;

  Future<bool>? _startOperation;
  Future<String?>? _stopOperation;
  int _generation = 0;
  bool _isRecording = false;
  bool _disposed = false;

  bool get isRecording => _isRecording;
  bool get isStarting => _startOperation != null;
  bool get isDisposed => _disposed;

  /// Invalidates a start operation that is still waiting on platform I/O.
  void cancelPendingStart() {
    if (_startOperation != null) _generation++;
  }

  Future<bool> start({
    required String path,
    required RecordingFormat format,
    required bool Function() canContinue,
  }) async {
    if (_disposed ||
        _isRecording ||
        _startOperation != null ||
        _stopOperation != null) {
      return false;
    }

    final generation = ++_generation;
    final operation = _startInternal(
      path: path,
      format: format,
      generation: generation,
      canContinue: canContinue,
    );
    _startOperation = operation;

    try {
      return await operation;
    } finally {
      if (identical(_startOperation, operation)) {
        _startOperation = null;
      }
    }
  }

  Future<bool> _startInternal({
    required String path,
    required RecordingFormat format,
    required int generation,
    required bool Function() canContinue,
  }) async {
    try {
      await engine.start(path: path, format: format);
    } catch (error, stackTrace) {
      try {
        await engine.stop();
      } catch (cleanupError, cleanupStackTrace) {
        debugPrint('Recorder cleanup after start failure failed: $cleanupError');
        debugPrintStack(stackTrace: cleanupStackTrace);
      }
      _isRecording = false;
      Error.throwWithStackTrace(error, stackTrace);
    }

    _isRecording = true;
    final shouldContinue = !_disposed &&
        generation == _generation &&
        canContinue();

    if (!shouldContinue) {
      await _stopStartedRecorder();
      return false;
    }

    return true;
  }

  Future<String?> stop() async {
    _generation++;
    final pendingStart = _startOperation;
    if (pendingStart != null) {
      try {
        await pendingStart;
      } catch (error, stackTrace) {
        debugPrint('Pending recorder start failed while stopping: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }

    if (!_isRecording) return null;
    return _stopStartedRecorder();
  }

  Future<String?> _stopStartedRecorder() {
    final existingStop = _stopOperation;
    if (existingStop != null) return existingStop;

    late final Future<String?> operation;
    operation = engine.stop().whenComplete(() {
      _isRecording = false;
      if (identical(_stopOperation, operation)) {
        _stopOperation = null;
      }
    });
    _stopOperation = operation;
    return operation;
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _generation++;

    final pendingStart = _startOperation;
    if (pendingStart != null) {
      try {
        await pendingStart;
      } catch (error, stackTrace) {
        debugPrint('Recorder start failed during disposal: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }

    if (_isRecording) {
      try {
        await _stopStartedRecorder();
      } catch (error, stackTrace) {
        debugPrint('Recorder stop failed during disposal: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    }

    await engine.dispose();
  }
}
