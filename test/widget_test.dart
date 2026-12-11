import 'package:flutter_test/flutter_test.dart';
import 'package:john_pork_call/features/calls/data/call_phrases.dart';
import 'package:john_pork_call/features/calls/domain/call_models.dart';

void main() {
  group('Call models', () {
    test('call states and types are defined', () {
      expect(CallType.values, contains(CallType.audio));
      expect(CallType.values, contains(CallType.video));
      expect(CallState.values, contains(CallState.idle));
      expect(CallState.values, contains(CallState.incoming));
      expect(CallState.values, contains(CallState.active));
      expect(CallState.values, contains(CallState.ended));
    });
  });

  group('Call phrases', () {
    test('each phrase collection contains playable phrases', () {
      expect(CallPhrases.audio, isNotEmpty);
      expect(CallPhrases.video, isNotEmpty);
      expect(CallPhrases.scary, isNotEmpty);
      expect(CallPhrases.audio.every((phrase) => phrase.isNotEmpty), isTrue);
      expect(CallPhrases.video.every((phrase) => phrase.isNotEmpty), isTrue);
      expect(CallPhrases.scary.every((phrase) => phrase.isNotEmpty), isTrue);
    });
  });
}
