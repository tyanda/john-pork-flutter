import 'dart:typed_data';

/// Checks a standard RIFF/WAVE header and verifies that the data chunk
/// contains a non-empty payload fully present in the byte buffer.
bool isValidWaveRecordingBytes(Uint8List bytes) {
  if (bytes.length < 44) return false;
  if (!_matchesAscii(bytes, 0, 'RIFF') || !_matchesAscii(bytes, 8, 'WAVE')) {
    return false;
  }

  final dataLength = ByteData.sublistView(bytes).getUint32(40, Endian.little);
  return dataLength > 0 && dataLength <= bytes.length - 44;
}

bool _matchesAscii(Uint8List bytes, int offset, String value) {
  for (var index = 0; index < value.length; index++) {
    if (bytes[offset + index] != value.codeUnitAt(index)) return false;
  }
  return true;
}
