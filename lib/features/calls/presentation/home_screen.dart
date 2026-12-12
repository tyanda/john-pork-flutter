import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:vibration/vibration.dart';
import 'package:camera/camera.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../application/call_lifecycle_guard.dart';
import '../application/camera_lifecycle_state.dart';
import '../application/camera_operation_queue.dart';
import '../application/call_recording_service.dart';
import '../application/call_speech_service.dart';
import '../data/audio_recorder_engine.dart';
import '../data/call_phrases.dart';
import '../data/flutter_tts_speech_engine.dart';
import '../data/recording_file_validator.dart';
import '../domain/call_models.dart';
import 'call_screens.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  CallType callType = CallType.video;
  CallState callState = CallState.idle;
  bool scaryMode = false;
  bool voiceEnabled = true;
  int _cameraIndex = 0;
  bool isRecording = false;
  int rejectCount = 0;
  Timer? incomingTimer;
  Timer? talkTimer;
  Timer? phraseTimer;
  Timer? stateResetTimer;
  Timer? scaryRetryTimer;
  Timer? glitchTimer;
  bool _cameraInitializing = false;
  bool _cameraRestartRequested = false;
  late final CallRecordingService _recordingService;
  bool _detaching = false;
  Future<void>? _recordingStopAfterPause;
  List<CameraDescription> _cameras = [];
  bool _cameraWasActiveBeforePause = false;
  bool _recordingWasActiveBeforePause = false;
  bool _pendingRecordingNotice = false;
  final Map<String, int> _activeRecordingShares = {};
  final Set<String> _pendingRecordingReleases = {};
  final CallLifecycleGuard _lifecycle = CallLifecycleGuard();
  final CameraOperationQueue _cameraOperations = CameraOperationQueue();
  CameraLifecycleState _cameraLifecycleState({int? availableCameraCount}) =>
      CameraLifecycleState(
        mounted: mounted,
        paused: _isAppPaused,
        endingCall: _endingCall,
        activeCall: callState == CallState.active,
        videoCall: callType == CallType.video,
        cameraInitializing: _cameraInitializing,
        controllerInitialized: cameraController?.value.isInitialized == true,
        availableCameraCount: availableCameraCount ?? _cameras.length,
      );
  bool get _isAppPaused => _lifecycle.isPaused;
  int get _appLifecycleGeneration => _lifecycle.generation;
  int _phraseLoopGeneration = 0;
  late final CallSpeechService _speechService;
  int seconds = 0;

  late AudioPlayer ringtonePlayer;
  CameraController? cameraController;
  String? recordingPath;

  String currentPhrase = "";
  int phraseIndex = 0;
  bool isGlitching = false;

  late AnimationController pulseController;
  late AnimationController shakeController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _speechService = CallSpeechService(engine: FlutterTtsSpeechEngine());
    _recordingService = CallRecordingService(engine: AudioRecorderEngine());
    ringtonePlayer = AudioPlayer();
    pulseController = AnimationController(vsync: this, duration: Duration(milliseconds: 1000))
      ..repeat(reverse: true);
    shakeController = AnimationController(vsync: this, duration: Duration(milliseconds: 120));
  }

  void _safeVibrate() {
    if (kIsWeb || defaultTargetPlatform == TargetPlatform.windows) return;
    unawaited(
      Vibration.vibrate(pattern: [0, 500, 500]).catchError(
        (Object error, StackTrace stackTrace) {
          debugPrint("Vibration unavailable: $error");
          debugPrintStack(stackTrace: stackTrace);
        },
      ),
    );
  }

  void _safeCancelVibration() {
    if (kIsWeb || defaultTargetPlatform == TargetPlatform.windows) return;
    unawaited(
      Vibration.cancel().catchError((Object error, StackTrace stackTrace) {
        debugPrint("Vibration cancellation failed: $error");
        debugPrintStack(stackTrace: stackTrace);
      }),
    );
  }

  Future<void> _runCleanupStep(
    String operation,
    Future<void> Function() cleanup,
  ) async {
    try {
      await cleanup();
    } catch (error, stackTrace) {
      debugPrint("$operation failed: $error");
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> initCamera() async {
    final initialState = _cameraLifecycleState();
    if (!initialState.callAllowsCamera || initialState.controllerInitialized) {
      return;
    }
    if (initialState.cameraInitializing) {
      _cameraRestartRequested = true;
      return;
    }
    if (!initialState.canInitialize) return;

    final cameraGeneration = _appLifecycleGeneration;
    _cameraInitializing = true;
    CameraController? controller;
    try {
      // Wait until an old preview/dispose request has released the platform camera.
      await _cameraOperations.waitUntilIdle();
      if (!_cameraLifecycleState().callAllowsCamera ||
          cameraGeneration != _appLifecycleGeneration) {
        return;
      }

      // Enumerate cameras only when a video call is accepted.
      _cameras = await availableCameras();
      if (!_cameraLifecycleState().callAllowsCamera ||
          cameraGeneration != _appLifecycleGeneration ||
          _cameras.isEmpty) {
        return;
      }

      final frontCameraIndex = _cameras.indexWhere(
        (item) => item.lensDirection == CameraLensDirection.front,
      );
      _cameraIndex = frontCameraIndex >= 0 ? frontCameraIndex : 0;
      final camera = _cameras[_cameraIndex];
      controller = CameraController(
        camera,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      cameraController = controller;
      await controller.initialize();

      if (_cameraLifecycleState().shouldKeepController &&
          cameraGeneration == _appLifecycleGeneration) {
        setState(() {});
      } else {
        await _runCleanupStep("Camera dispose after initialization", controller.dispose);
        if (identical(cameraController, controller)) {
          cameraController = null;
        }
      }
    } catch (error, stackTrace) {
      debugPrint("Camera init failed: $error");
      debugPrintStack(stackTrace: stackTrace);
      if (controller != null) {
        await _runCleanupStep("Camera dispose after initialization failure", controller.dispose);
      }
      if (identical(cameraController, controller)) {
        cameraController = null;
      }
    } finally {
      _finishCameraOperation();
    }
  }

  Future<void> _runCameraPreviewAction(
    CameraController controller,
    Future<void> Function() action,
  ) {
    return _cameraOperations.enqueue(() async {
      if (!mounted ||
          !identical(cameraController, controller) ||
          !controller.value.isInitialized) {
        return;
      }
      await action();
    });
  }

  void _finishCameraOperation() {
    _cameraInitializing = false;
    if (!_cameraRestartRequested) return;

    _cameraRestartRequested = false;
    if (_cameraLifecycleState().canInitialize) {
      unawaited(initCamera());
    }
  }

  Future<void> flipCamera() async {
    final initialState = _cameraLifecycleState();
    if (!initialState.canSwitch) return;

    final cameraGeneration = _appLifecycleGeneration;
    _cameraInitializing = true;
    // Cycle by device index rather than lens direction. Some platform
    // implementations (notably Windows) do not distinguish front/back lenses.
    final nextCameraIndex = (_cameraIndex + 1) % _cameras.length;
    final nextCamera = _cameras[nextCameraIndex];

    final previousController = cameraController;
    cameraController = null;
    try {
      if (previousController != null) {
        await _cameraOperations.waitUntilIdle();
        if (!_cameraLifecycleState().shouldKeepController ||
            cameraGeneration != _appLifecycleGeneration) {
          return;
        }
        await _runCleanupStep("Previous camera dispose", previousController.dispose);
      }
      if (!_cameraLifecycleState().shouldKeepController ||
          cameraGeneration != _appLifecycleGeneration) {
        return;
      }

      final nextController = CameraController(
        nextCamera,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      cameraController = nextController;
      await nextController.initialize();

      if (_cameraLifecycleState().shouldKeepController &&
          cameraGeneration == _appLifecycleGeneration) {
        _cameraIndex = nextCameraIndex;
        setState(() {});
      } else {
        await _runCleanupStep("Switched camera dispose", nextController.dispose);
        cameraController = null;
      }
    } catch (error, stackTrace) {
      debugPrint("Camera switch failed: $error");
      debugPrintStack(stackTrace: stackTrace);
      final failedController = cameraController;
      cameraController = null;
      if (failedController != null) {
        await _runCleanupStep("Failed camera dispose", failedController.dispose);
      }
      if (mounted) setState(() {});
    } finally {
      _finishCameraOperation();
    }
  }

  Future<void> toggleRecording() async {
    if (!mounted || _isAppPaused || _endingCall || callState != CallState.active) {
      return;
    }
    if (isRecording || _recordingService.isRecording) {
      await _stopRecording();
      return;
    }

    final lifecycleGeneration = _appLifecycleGeneration;
    try {
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      late final String path;

      if (kIsWeb) {
        // The Web recorder returns a browser-managed Blob URL, not a file path.
        path = "john_pork_$timestamp.wav";
      } else {
        final permission = await Permission.microphone.request();
        if (!mounted ||
            _isAppPaused ||
            _endingCall ||
            callState != CallState.active ||
            lifecycleGeneration != _appLifecycleGeneration ||
            !permission.isGranted) {
          return;
        }

        final directory = await getTemporaryDirectory();
        if (!mounted ||
            _isAppPaused ||
            _endingCall ||
            callState != CallState.active ||
            lifecycleGeneration != _appLifecycleGeneration) {
          return;
        }
        path = "${directory.path}/john_pork_$timestamp.m4a";
      }

      final started = await _recordingService.start(
        path: path,
        format: kIsWeb ? RecordingFormat.wav : RecordingFormat.native,
        canContinue: () =>
            mounted &&
            !_isAppPaused &&
            !_endingCall &&
            !_detaching &&
            callState == CallState.active &&
            lifecycleGeneration == _appLifecycleGeneration,
      );
      if (!mounted) return;
      if (started) setState(() => isRecording = true);
    } catch (error, stackTrace) {
      debugPrint("Recording start failed: $error");
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Ошибка записи: $error")),
        );
      }
    }
  }

  String _recordingSavedMessage(String path) {
    return kIsWeb ? "Запись готова к скачиванию" : "Запись сохранена: $path";
  }

  Future<void> _stopRecording({bool showSnackBar = true}) async {
    try {
      final path = await _recordingService.stop();
      if (isRecording && mounted) setState(() => isRecording = false);
      if (path == null) return;

      final isValidFile = await isRecordingFileValid(path);
      if (!isValidFile || !mounted) {
        await _releaseRecordingPath(path);
        return;
      }
      if (path != null && isValidFile) {
        final previousPath = recordingPath;
        setState(() => recordingPath = path);
        if (previousPath != null && previousPath != path) {
          await _releaseRecordingPath(previousPath);
          if (!mounted) return;
        }
        if (showSnackBar) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_recordingSavedMessage(path))),
          );
        } else {
          _pendingRecordingNotice = true;
        }
      }
    } catch (error, stackTrace) {
      debugPrint("Recording stop failed: $error");
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) {
        setState(() => isRecording = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Ошибка остановки записи: $error")),
        );
      }
    }
  }

  void startIncoming() {
    if (!mounted || _detaching) return;
    stateResetTimer?.cancel();
    scaryRetryTimer?.cancel();
    setState(() {
      callState = CallState.incoming;
      currentPhrase = "";
    });
    _safeVibrate();
    incomingTimer?.cancel();
    incomingTimer = Timer(const Duration(seconds: 20), () {
      if (mounted && callState == CallState.incoming) declineCall();
    });
  }

  Future<void> acceptCall() async {
    if (!mounted || callState != CallState.incoming) return;
    incomingTimer?.cancel();
    unawaited(_runCleanupStep("Ringtone stop", ringtonePlayer.stop));
    setState(() {
      callState = CallState.active;
      seconds = 0;
      phraseIndex = 0;
    });
    if (callType == CallType.video) initCamera();
    talkTimer?.cancel();
    phraseTimer?.cancel();
    talkTimer = Timer.periodic(Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => seconds++);
      if (scaryMode && seconds == 12) triggerGlitch();
    });
    await Future.delayed(const Duration(milliseconds: 600));
    if (!mounted || _isAppPaused || callState != CallState.active) return;
    _startPhraseLoop();
  }

  void declineCall() {
    if (!mounted || callState != CallState.incoming) return;
    incomingTimer?.cancel();
    unawaited(_runCleanupStep("Ringtone stop", ringtonePlayer.stop));
    _safeCancelVibration();
    setState(() {
      rejectCount++;
      if (rejectCount >= 3) {
        callState = CallState.incoming;
        scaryMode = true;
        currentPhrase = "ТЫ 3 РАЗА ОТКЛОНИЛ! ТЕПЕРЬ Я ЗЛОЙ";
        speak("Ты три раза отклонил! Теперь я злой!", scary: true);
        scaryRetryTimer?.cancel();
        scaryRetryTimer = Timer(Duration(milliseconds: 800), () {
          if (mounted && callState == CallState.incoming) startIncoming();
        });
        rejectCount = 0;
        return;
      }
      callState = CallState.ended;
    });
    stateResetTimer?.cancel();
    stateResetTimer = Timer(Duration(seconds: 2), () {
      if (mounted && callState == CallState.ended) setState(() => callState = CallState.idle);
    });
  }

  bool _endingCall = false;

  void _startPhraseLoop() {
    if (!mounted || _isAppPaused || callState != CallState.active) return;
    final generation = ++_phraseLoopGeneration;
    unawaited(_runPhraseLoop(generation));
  }

  void _stopPhraseLoop() {
    _phraseLoopGeneration++;
    phraseTimer?.cancel();
    phraseTimer = null;
  }

  Future<void> _runPhraseLoop(int generation) async {
    while (mounted &&
        !_isAppPaused &&
        callState == CallState.active &&
        generation == _phraseLoopGeneration) {
      await speakNext();
      if (!mounted ||
          _isAppPaused ||
          callState != CallState.active ||
          generation != _phraseLoopGeneration) {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 700));
    }
  }

  Future<void> endCall() async {
    if (!mounted || _endingCall || callState != CallState.active) return;
    _endingCall = true;
    _cameraRestartRequested = false;
    talkTimer?.cancel();
    _stopPhraseLoop();
    incomingTimer?.cancel();

    try {
      // Each cleanup operation is isolated so one plugin failure cannot prevent
      // the remaining resources from being released.
      await _runCleanupStep("TTS stop", _speechService.stop);
      await _runCleanupStep("Recording stop", () async {
        await _stopRecording();
      });

      final controller = cameraController;
      cameraController = null;
      if (controller != null && !_cameraInitializing) {
        await _cameraOperations.waitUntilIdle();
        await _runCleanupStep("Camera dispose", controller.dispose);
      }
      // An in-flight camera operation owns its controller and will dispose it
      // when it observes _endingCall after its pending await completes.
    } finally {
      _endingCall = false;
    }

    if (!mounted) return;
    setState(() {
      callState = CallState.ended;
      isGlitching = false;
    });
    stateResetTimer?.cancel();
    stateResetTimer = Timer(const Duration(seconds: 2), () {
      if (mounted && callState == CallState.ended) {
        setState(() => callState = CallState.idle);
      }
    });
  }

  void triggerGlitch() {
    setState(() => isGlitching = true);
    shakeController.repeat(reverse: true);
    speak("Я ВИЖУ ТЕБЯ! ПОЧЕМУ ТЫ НЕ ОТВЕТИЛ В ПРОШЛЫЙ РАЗ?", scary: true);
    glitchTimer?.cancel();
    glitchTimer = Timer(Duration(seconds: 3), () {
      if (mounted) setState(() => isGlitching = false);
      if (mounted) shakeController.stop();
    });
  }

  Future<void> speakNext() async {
    List<String> list = callType == CallType.video ? CallPhrases.video : CallPhrases.audio;
    if (scaryMode && seconds > 15 && Random().nextDouble() > 0.6) {
      list = CallPhrases.scary;
    }
    String phrase = list[phraseIndex % list.length];
    phraseIndex++;
    if (!mounted || callState != CallState.active) return;
    setState(() => currentPhrase = phrase);
    await speak(phrase);
  }

  Future<void> speak(String text, {bool scary = false}) {
    if (!voiceEnabled || !mounted) return Future<void>.value();
    return _speechService.speak(text, scary: scary);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive:
        // Do not destroy resources for a transient system interruption.
        break;
      case AppLifecycleState.paused:
        _handleAppPaused();
        break;
      case AppLifecycleState.detached:
        unawaited(_cleanupForDetach());
        break;
      case AppLifecycleState.resumed:
        unawaited(_handleAppResumed());
        break;
      case AppLifecycleState.hidden:
        // Hidden can precede paused on desktop; keep cleanup idempotent.
        _handleAppPaused();
        break;
    }
  }

  void _handleAppPaused() {
    if (_isAppPaused) return;
    _lifecycle.pause();
    _cameraWasActiveBeforePause = callState == CallState.active &&
        callType == CallType.video &&
        (cameraController?.value.isInitialized == true || _cameraInitializing);
    _recordingWasActiveBeforePause =
        isRecording || _recordingService.isRecording || _recordingService.isStarting;
    _recordingService.cancelPendingStart();
    talkTimer?.cancel();
    talkTimer = null;
    _stopPhraseLoop();
    incomingTimer?.cancel();
    stateResetTimer?.cancel();
    scaryRetryTimer?.cancel();
    glitchTimer?.cancel();
    if (isGlitching) {
      isGlitching = false;
      if (mounted) setState(() {});
    }
    shakeController.stop();
    unawaited(_runCleanupStep("TTS stop", _speechService.stop));
    _safeCancelVibration();
    if (_recordingWasActiveBeforePause) {
      _recordingStopAfterPause = _runCleanupStep("Recording stop", () async {
        await _stopRecording(showSnackBar: false);
      });
    }
    final controller = cameraController;
    if (controller != null && _cameraWasActiveBeforePause) {
      if (_cameraInitializing) {
        // The in-flight camera operation owns this controller and will dispose
        // it after initialize completes if the app is still paused or detached.
      } else if (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS)) {
        unawaited(_runCameraPreviewAction(controller, controller.pausePreview).catchError((Object error) {
          debugPrint("Camera pause failed: $error");
        }));
      } else {
        cameraController = null;
        unawaited(_cameraOperations.enqueue(
          () => _runCleanupStep("Camera dispose", controller.dispose),
        ).catchError((Object error) {
          debugPrint("Camera dispose after pause failed: $error");
        }));
      }
    }
  }

  Future<void> _handleAppResumed() async {
    if (!mounted || _detaching || !_isAppPaused) return;
    final resumeGeneration = _lifecycle.resume();
    if (callState == CallState.ended) {
      setState(() => isGlitching = false);
      shakeController.stop();
      stateResetTimer?.cancel();
      stateResetTimer = Timer(const Duration(seconds: 2), () {
        if (mounted && callState == CallState.ended) {
          setState(() => callState = CallState.idle);
        }
      });
      return;
    }
    if (callState == CallState.incoming) {
      incomingTimer?.cancel();
      incomingTimer = Timer(const Duration(seconds: 20), () {
        if (mounted && callState == CallState.incoming) declineCall();
      });
      return;
    }
    if (callState != CallState.active) return;
    talkTimer?.cancel();
    talkTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || callState != CallState.active) {
        timer.cancel();
        return;
      }
      setState(() => seconds++);
      if (scaryMode && seconds == 12) triggerGlitch();
    });
    if (_cameraWasActiveBeforePause && callType == CallType.video) {
      final isMobile = !kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS);
      final mobileController = cameraController;
      if (isMobile &&
          mobileController != null &&
          mobileController.value.isInitialized) {
        try {
          await _runCameraPreviewAction(
            mobileController,
            mobileController.resumePreview,
          );
          if (!_cameraLifecycleState().controllerInitialized) {
            await initCamera();
          }
        } catch (error) {
          debugPrint("Camera resume failed: $error");
          await initCamera();
        }
      } else {
        await initCamera();
      }
    }
    final recordingStop = _recordingStopAfterPause;
    if (!_lifecycle.isCurrent(resumeGeneration) ||
        !mounted ||
        callState != CallState.active) {
      return;
    }
    if (recordingStop != null) {
      await recordingStop;
      _recordingStopAfterPause = null;
      if (!_lifecycle.isCurrent(resumeGeneration)) return;
    }
    if (!_lifecycle.isCurrent(resumeGeneration) ||
        !mounted ||
        callState != CallState.active) {
      return;
    }
    _cameraWasActiveBeforePause = false;
    _recordingWasActiveBeforePause = false;
    if (_pendingRecordingNotice && recordingPath != null) {
      _pendingRecordingNotice = false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_recordingSavedMessage(recordingPath!))),
      );
    }
    if (voiceEnabled && currentPhrase.isNotEmpty) {
      await speak(currentPhrase);
    }
    if (!_lifecycle.isCurrent(resumeGeneration) ||
        !mounted ||
        callState != CallState.active) {
      return;
    }
    _startPhraseLoop();
  }

  Future<void> _cleanupForDetach() async {
    if (_detaching) return;
    _detaching = true;
    _lifecycle.invalidate();
    _cameraRestartRequested = false;

    _stopPhraseLoop();
    talkTimer?.cancel();
    talkTimer = null;
    incomingTimer?.cancel();
    stateResetTimer?.cancel();
    scaryRetryTimer?.cancel();
    glitchTimer?.cancel();
    _safeCancelVibration();

    // Do not let a failed TTS stop or recording stop skip camera disposal.
    await _runCleanupStep("Lifecycle TTS stop", _speechService.stop);
    await _runCleanupStep("Lifecycle recording stop", () async {
      await _stopRecording(showSnackBar: false);
    });

    final controller = cameraController;
    cameraController = null;
    if (controller != null && !_cameraInitializing) {
      await _cameraOperations.waitUntilIdle();
      await _runCleanupStep("Lifecycle camera dispose", controller.dispose);
    }
    // An in-flight camera operation owns its controller and will dispose it
    // after its pending initialization/switch completes.
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _lifecycle.invalidate();
    _cameraRestartRequested = false;
    incomingTimer?.cancel();
    talkTimer?.cancel();
    phraseTimer?.cancel();
    stateResetTimer?.cancel();
    scaryRetryTimer?.cancel();
    glitchTimer?.cancel();
    pulseController.dispose();
    shakeController.dispose();
    final controller = cameraController;
    cameraController = null;
    if (controller != null && !_cameraInitializing) {
      unawaited(_cameraOperations.enqueue(
        () => _runCleanupStep("Dispose camera", controller.dispose),
      ));
    }
    // When initialization or a camera switch is in flight, that operation
    // remains responsible for disposing its controller after its await point.
    unawaited(_runCleanupStep("Dispose TTS", _speechService.dispose));
    unawaited(_runCleanupStep("Dispose ringtone player", ringtonePlayer.dispose));
    unawaited(_runCleanupStep("Dispose recording service", _recordingService.dispose));
    final lastRecordingPath = recordingPath;
    if (lastRecordingPath != null) {
      unawaited(_releaseRecordingPath(lastRecordingPath));
    }
    super.dispose();
  }

  Future<void> _releaseRecordingPath(String path) async {
    if (!kIsWeb || !path.startsWith("blob:")) return;
    if ((_activeRecordingShares[path] ?? 0) > 0) {
      _pendingRecordingReleases.add(path);
      return;
    }
    await releaseRecordingFile(path);
  }

  Future<void> _shareRecording() async {
    final path = recordingPath;
    if (path == null || path.trim().isEmpty) return;

    _activeRecordingShares.update(path, (count) => count + 1, ifAbsent: () => 1);
    try {
      await Share.shareXFiles([XFile(path)]);
    } catch (error, stackTrace) {
      debugPrint("Recording share failed: $error");
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Не удалось поделиться записью: $error")),
        );
      }
    } finally {
      final remainingShares = (_activeRecordingShares[path] ?? 1) - 1;
      if (remainingShares <= 0) {
        _activeRecordingShares.remove(path);
        if (_pendingRecordingReleases.remove(path)) {
          await releaseRecordingFile(path);
        }
      } else {
        _activeRecordingShares[path] = remainingShares;
      }
    }
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        color: isGlitching ? Colors.red.shade900 : Colors.black,
        child: PhoneCallShell(
          child: SafeArea(child: _buildCurrentScreen()),
        ),
      ),
    );
  }


  Widget _buildCurrentScreen() {
    switch (callState) {
      case CallState.idle:
        return CallIdleScreen(
          callType: callType,
          scaryMode: scaryMode,
          voiceEnabled: voiceEnabled,
          onCallTypeChanged: (value) => setState(() => callType = value),
          onWaitForCall: startIncoming,
          onPlaceCall: () {
            startIncoming();
            Future.delayed(const Duration(milliseconds: 300), acceptCall);
          },
          onScaryModeChanged: (value) => setState(() => scaryMode = value),
          onVoiceChanged: (value) {
            setState(() => voiceEnabled = value);
            unawaited(_speechService.setEnabled(value));
          },
        );
      case CallState.incoming:
        return IncomingCallScreen(
          callType: callType,
          isGlitching: isGlitching,
          pulseController: pulseController,
          onDecline: declineCall,
          onAccept: acceptCall,
        );
      case CallState.active:
        if (callType == CallType.video) {
          return ActiveVideoCallScreen(
            seconds: seconds,
            isRecording: isRecording,
            isGlitching: isGlitching,
            currentPhrase: currentPhrase,
            cameraController: cameraController,
            onToggleRecording: toggleRecording,
            onEndCall: endCall,
            onFlipCamera: flipCamera,
          );
        }
        return ActiveAudioCallScreen(
          seconds: seconds,
          isRecording: isRecording,
          isGlitching: isGlitching,
          currentPhrase: currentPhrase,
          onToggleRecording: toggleRecording,
          onEndCall: endCall,
          onShareRecording: _shareRecording,
        );
      case CallState.ended:
        return EndedCallScreen(
          seconds: seconds,
          hasRecording: recordingPath != null,
          onShareRecording: _shareRecording,
          onReturnHome: () => setState(() => callState = CallState.idle),
        );
    }
  }


}
