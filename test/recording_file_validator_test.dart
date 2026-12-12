import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:john_pork_call/features/calls/data/recording_file_validator.dart';

void main() {
  group('Recording file validation on IO platforms', () {
    test('rejects empty and whitespace-only paths', () async {
      expect(await isRecordingFileValid(''), isFalse);
      expect(await isRecordingFileValid('   '), isFalse);
    });

    test('rejects a path that does not exist', () async {
      final directory =
          await Directory.systemTemp.createTemp('john_pork_recording_test_');
      addTearDown(() => directory.delete(recursive: true));

      final missingPath = [
        directory.path,
        'missing.m4a',
      ].join(Platform.pathSeparator);

      expect(await isRecordingFileValid(missingPath), isFalse);
    });

    test('rejects an empty recording file', () async {
      final directory =
          await Directory.systemTemp.createTemp('john_pork_recording_test_');
      addTearDown(() => directory.delete(recursive: true));

      final file = File([
        directory.path,
        'empty.m4a',
      ].join(Platform.pathSeparator));
      await file.writeAsBytes(const []);

      expect(await isRecordingFileValid(file.path), isFalse);
    });

    test('accepts a recording file containing data', () async {
      final directory =
          await Directory.systemTemp.createTemp('john_pork_recording_test_');
      addTearDown(() => directory.delete(recursive: true));

      final file = File([
        directory.path,
        'recording.m4a',
      ].join(Platform.pathSeparator));
      await file.writeAsBytes([1, 2, 3]);

      expect(await isRecordingFileValid(file.path), isTrue);
    });
  });
}
