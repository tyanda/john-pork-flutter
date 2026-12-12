import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:john_pork_call/features/calls/domain/call_models.dart';
import 'package:john_pork_call/features/calls/presentation/call_screens.dart';

const _screenSizes = <Size>[
  Size(320, 480),
  Size(390, 844),
  Size(1280, 720),
  Size(1920, 1080),
];

void main() {
  group('Call screen responsive layout', () {
    testWidgets('idle screen stays within bounds at common window sizes', (
      tester,
    ) async {
      for (final size in _screenSizes) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SafeArea(
                child: CallIdleScreen(
                  callType: CallType.video,
                  scaryMode: false,
                  voiceEnabled: true,
                  onCallTypeChanged: (_) {},
                  onWaitForCall: () {},
                  onPlaceCall: () {},
                  onScaryModeChanged: (_) {},
                  onVoiceChanged: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          tester.takeException(),
          isNull,
          reason: 'Idle screen overflowed at $size',
        );
      }

      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('incoming screen has one rendered caller title and no overflow', (
      tester,
    ) async {
      for (final size in _screenSizes) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SafeArea(
                child: IncomingCallScreen(
                  callType: CallType.video,
                  isGlitching: false,
                  pulseController: const AlwaysStoppedAnimation<double>(1),
                  onDecline: () {},
                  onAccept: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('John Pork'), findsOneWidget);
        expect(
          tester.takeException(),
          isNull,
          reason: 'Incoming screen overflowed at $size',
        );
      }

      await tester.binding.setSurfaceSize(null);
    });
    testWidgets('active audio screen stays within phone-sized viewports', (
      tester,
    ) async {
      for (final size in _screenSizes) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SafeArea(
                child: PhoneCallShell(
                  forcePhoneFrame: true,
                  child: ActiveAudioCallScreen(
                    seconds: 42,
                    isRecording: false,
                    isGlitching: false,
                    currentPhrase: 'Привет! Как дела?',
                    onToggleRecording: () {},
                    onEndCall: () {},
                    onShareRecording: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Active audio screen overflowed at $size',
        );
      }
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('active video screen renders without camera and without overflow', (
      tester,
    ) async {
      for (final size in _screenSizes) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SafeArea(
                child: PhoneCallShell(
                  forcePhoneFrame: true,
                  child: ActiveVideoCallScreen(
                    seconds: 42,
                    isRecording: false,
                    isGlitching: false,
                    currentPhrase: 'Привет! Как дела?',
                    cameraController: null,
                    onToggleRecording: () {},
                    onEndCall: () {},
                    onFlipCamera: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Active video screen overflowed at $size',
        );
      }
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets('phone shell stays inside desktop viewport sizes', (tester) async {
      for (final size in _screenSizes) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PhoneCallShell(
                forcePhoneFrame: true,
                child: const ColoredBox(color: Colors.black),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('9:41'), findsOneWidget);
        expect(
          tester.takeException(),
          isNull,
          reason: 'Phone shell overflowed at $size',
        );
      }

      await tester.binding.setSurfaceSize(null);
    });

  });
}
