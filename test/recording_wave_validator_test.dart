import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:john_pork_call/features/calls/data/recording_wave_validator.dart';

Uint8List validWave({int payloadSize = 4}) {
  final bytes = Uint8List(44 + payloadSize);
  bytes.setRange(0, 4, 'RIFF'.codeUnits);
  ByteData.sublistView(bytes).setUint32(4, bytes.length - 8, Endian.little);
  bytes.setRange(8, 12, 'WAVE'.codeUnits);
  bytes.setRange(12, 16, 'fmt '.codeUnits);
  ByteData.sublistView(bytes).setUint32(16, 16, Endian.little);
  ByteData.sublistView(bytes).setUint16(20, 1, Endian.little);
  ByteData.sublistView(bytes).setUint16(22, 1, Endian.little);
  ByteData.sublistView(bytes).setUint32(24, 44100, Endian.little);
  ByteData.sublistView(bytes).setUint32(28, 88200, Endian.little);
  ByteData.sublistView(bytes).setUint16(32, 2, Endian.little);
  ByteData.sublistView(bytes).setUint16(34, 16, Endian.little);
  bytes.setRange(36, 40, 'data'.codeUnits);
  ByteData.sublistView(bytes).setUint32(40, payloadSize, Endian.little);
  for (var i = 44; i < bytes.length; i++) {
    bytes[i] = 128 + (i % 64);
  }
  return bytes;
}

void main() {
  group('isValidWaveRecordingBytes', () {
    test('accepts a WAV file with a complete non-empty payload', () {
      expect(isValidWaveRecordingBytes(validWave()), isTrue);
    });

    test('rejects empty and truncated buffers', () {
      expect(isValidWaveRecordingBytes(Uint8List(0)), isFalse);
      expect(isValidWaveRecordingBytes(Uint8List(43)), isFalse);
    });

    test('rejects invalid RIFF and WAVE signatures', () {
      final invalidRiff = validWave()..[0] = 0;
      final invalidWave = validWave()..[8] = 0;
      expect(isValidWaveRecordingBytes(invalidRiff), isFalse);
      expect(isValidWaveRecordingBytes(invalidWave), isFalse);
    });

    test('rejects files that declare no audio payload', () {
      expect(isValidWaveRecordingBytes(validWave(payloadSize: 0)), isFalse);
    });

    test('rejects a payload length larger than the available bytes', () {
      final bytes = validWave();
      ByteData.sublistView(bytes).setUint32(40, 1000, Endian.little);
      expect(isValidWaveRecordingBytes(bytes), isFalse);
    });
  });
}
