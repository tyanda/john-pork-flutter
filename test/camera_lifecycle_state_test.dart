import 'package:flutter_test/flutter_test.dart';
import 'package:john_pork_call/features/calls/application/camera_lifecycle_state.dart';

CameraLifecycleState state({
  bool mounted = true,
  bool paused = false,
  bool endingCall = false,
  bool activeCall = true,
  bool videoCall = true,
  bool cameraInitializing = false,
  bool controllerInitialized = false,
  int availableCameraCount = 2,
}) =>
    CameraLifecycleState(
      mounted: mounted,
      paused: paused,
      endingCall: endingCall,
      activeCall: activeCall,
      videoCall: videoCall,
      cameraInitializing: cameraInitializing,
      controllerInitialized: controllerInitialized,
      availableCameraCount: availableCameraCount,
    );

void main() {
  group('CameraLifecycleState', () {
    test('allows initialization for an active video call', () {
      expect(state().canInitialize, isTrue);
      expect(state().shouldKeepController, isTrue);
    });

    test('blocks initialization when the widget is unmounted', () {
      expect(state(mounted: false).canInitialize, isFalse);
      expect(state(mounted: false).shouldKeepController, isFalse);
    });

    test('blocks initialization while paused or ending', () {
      expect(state(paused: true).canInitialize, isFalse);
      expect(state(endingCall: true).canInitialize, isFalse);
    });

    test('blocks camera access for audio calls and inactive calls', () {
      expect(state(videoCall: false).canInitialize, isFalse);
      expect(state(activeCall: false).canInitialize, isFalse);
    });

    test('does not initialize an already initialized or busy controller', () {
      expect(state(controllerInitialized: true).canInitialize, isFalse);
      expect(state(cameraInitializing: true).canInitialize, isFalse);
    });

    test('switches only when multiple cameras are available and no op is active', () {
      expect(state().canSwitch, isTrue);
      expect(state(availableCameraCount: 1).canSwitch, isFalse);
      expect(state(cameraInitializing: true).canSwitch, isFalse);
      expect(state(paused: true).canSwitch, isFalse);
    });
  });
}
