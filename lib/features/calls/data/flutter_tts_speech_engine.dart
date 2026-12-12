import 'package:flutter_tts/flutter_tts.dart';

import '../application/call_speech_service.dart';

/// Adapter around flutter_tts. The application service owns sequencing and
/// cancellation; this class only forwards platform operations.
class FlutterTtsSpeechEngine implements SpeechEngine {
  FlutterTtsSpeechEngine() : _tts = FlutterTts();

  final FlutterTts _tts;

  @override
  Future<void> initialize() async {
    await _tts.setLanguage('ru-RU');
    await _tts.setPitch(0.7);
    await _tts.setSpeechRate(0.9);
    await _tts.setVolume(1.0);
    await _tts.awaitSpeakCompletion(true);
  }

  @override
  Future<void> setPitch(double pitch) async {
    await _tts.setPitch(pitch);
  }

  @override
  Future<void> setSpeechRate(double rate) async {
    await _tts.setSpeechRate(rate);
  }

  @override
  Future<void> setLanguage(String language) async {
    await _tts.setLanguage(language);
  }

  @override
  Future<void> speak(String text) async {
    await _tts.speak(text);
  }

  @override
  Future<void> stop() async {
    await _tts.stop();
  }
}
