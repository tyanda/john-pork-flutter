/// Immutable camera lifecycle snapshot used to decide whether a camera
/// operation may start, continue, or switch devices.
class CameraLifecycleState {
  const CameraLifecycleState({
    required this.mounted,
    required this.paused,
    required this.endingCall,
    required this.activeCall,
    required this.videoCall,
    required this.cameraInitializing,
    required this.controllerInitialized,
    required this.availableCameraCount,
  });

  final bool mounted;
  final bool paused;
  final bool endingCall;
  final bool activeCall;
  final bool videoCall;
  final bool cameraInitializing;
  final bool controllerInitialized;
  final int availableCameraCount;

  bool get callAllowsCamera =>
      mounted && !paused && !endingCall && activeCall && videoCall;

  bool get canInitialize =>
      callAllowsCamera && !cameraInitializing && !controllerInitialized;

  bool get shouldKeepController => callAllowsCamera;

  bool get canSwitch =>
      callAllowsCamera && !cameraInitializing && availableCameraCount > 1;
}
