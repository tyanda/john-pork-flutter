import 'dart:async';
import 'dart:math';
import 'features/calls/application/call_lifecycle_guard.dart';
import 'features/calls/application/camera_lifecycle_state.dart';
import 'features/calls/application/call_recording_service.dart';
import 'features/calls/data/audio_recorder_engine.dart';
import 'features/calls/application/call_speech_service.dart';
import 'features/calls/data/flutter_tts_speech_engine.dart';
import 'features/calls/domain/call_models.dart';
import 'features/calls/data/call_phrases.dart';
import 'features/calls/data/recording_file_validator.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:vibration/vibration.dart';
import 'package:camera/camera.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const JohnPorkApp());
}

class JohnPorkApp extends StatelessWidget {
  const JohnPorkApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'John Pork Звонит',
      theme: ThemeData.dark().copyWith(scaffoldBackgroundColor: Colors.black),
      home: HomeScreen(),
    );
  }
}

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
      if (!mounted) return;
      if (isRecording) setState(() => isRecording = false);
      final isValidFile = path != null && await isRecordingFileValid(path);
      if (!mounted) return;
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
    if (!mounted) return;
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
        unawaited(controller.pausePreview().catchError((Object error) {
          debugPrint("Camera pause failed: $error");
        }));
      } else {
        cameraController = null;
        unawaited(_runCleanupStep("Camera dispose", controller.dispose));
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
      if (isMobile && cameraController?.value.isInitialized == true) {
        try {
          await cameraController!.resumePreview();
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
      unawaited(_runCleanupStep("Dispose camera", controller.dispose));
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

  String formatTime(int s) {
    int m = s ~/ 60;
    int sec = s % 60;
    return "${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AnimatedContainer(
        duration: Duration(milliseconds: 300),
        color: isGlitching ? Colors.red.shade900 : Colors.black,
        child: SafeArea(child: _buildByState()),
      ),
    );
  }

  Widget _buildByState() {
    switch (callState) {
      case CallState.idle:
        return _buildIdle();
      case CallState.incoming:
        return _buildIncoming();
      case CallState.active:
        return callType == CallType.video ? _buildActiveVideo() : _buildActiveAudio();
      case CallState.ended:
        return _buildEnded();
    }
  }

  Widget _buildIdle() {
    return Padding(
      padding: EdgeInsets.all(24),
      child: Column(
        children: [
          SizedBox(height: 20),
          Text("JOHN PORK",
              style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: 2)),
          Text("ЗВОНИТ • FLUTTER",
              style:
                  TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.pinkAccent)),
          SizedBox(height: 6),
          Text("v2.0 с камерой и записью", style: TextStyle(color: Colors.white54, fontSize: 12)),
          SizedBox(height: 24),
          Container(
            padding: EdgeInsets.all(4),
            decoration:
                BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              Expanded(child: _tabButton("📞 Аудио", CallType.audio)),
              Expanded(child: _tabButton("📹 Видео", CallType.video)),
            ]),
          ),
          SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Image.asset(
                callType == CallType.video
                    ? "assets/john_pork_video.jpg"
                    : "assets/john_pork_audio.jpg",
                height: 200,
                width: double.infinity,
                fit: BoxFit.cover),
          ),
          Spacer(),
          SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                  onPressed: () => startIncoming(),
                  child: Text("ЖДАТЬ ЗВОНКА",
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)))),
          SizedBox(height: 10),
          SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white12,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                  onPressed: () {
                    startIncoming();
                    Future.delayed(Duration(milliseconds: 300), acceptCall);
                  },
                  child: Text("ПОЗВОНИТЬ САМОМУ"))),
          SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            _switchTile("😱 Страшный", scaryMode, (v) => setState(() => scaryMode = v)),
            _switchTile("🔊 Голос", voiceEnabled, (v) {
              setState(() => voiceEnabled = v);
              unawaited(_speechService.setEnabled(v));
            }),
          ]),
        ],
      ),
    );
  }

  Widget _tabButton(String label, CallType type) {
    bool active = callType == type;
    return GestureDetector(
      onTap: () => setState(() => callType = type),
      child: Container(
          padding: EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
              color: active ? Colors.white : Colors.transparent,
              borderRadius: BorderRadius.circular(8)),
          child: Center(
              child: Text(label,
                  style: TextStyle(
                      color: active ? Colors.black : Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13)))),
    );
  }

  Widget _switchTile(String label, bool value, Function(bool) onChanged) {
    return Row(children: [
      Text(label, style: TextStyle(fontSize: 12)),
      SizedBox(width: 6),
      Switch(
          value: value,
          onChanged: onChanged,
          activeThumbColor: Colors.pinkAccent,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap)
    ]);
  }

  Widget _buildIncoming() {
    bool isVideo = callType == CallType.video;
    return Stack(children: [
      if (isVideo)
        Positioned.fill(child: Image.asset("assets/john_pork_video.jpg", fit: BoxFit.cover)),
      Container(color: Colors.black.withValues(alpha: isVideo ? 0.3 : 0.85)),
      Column(children: [
        SizedBox(height: 60),
        Text(isVideo ? "FaceTime видео..." : "Входящий вызов...",
            style: TextStyle(color: Colors.white70)),
        SizedBox(height: 20),
        ScaleTransition(
            scale: Tween(begin: 0.95, end: 1.05)
                .animate(CurvedAnimation(parent: pulseController, curve: Curves.easeInOut)),
            child: CircleAvatar(
                radius: 70,
                backgroundImage: AssetImage(
                    isVideo ? "assets/john_pork_video.jpg" : "assets/john_pork_audio.jpg"))),
        SizedBox(height: 20),
        Text("John Pork", style: TextStyle(fontSize: 36, fontWeight: FontWeight.bold)),
        Text(isVideo ? "FaceTime • +1 (555) PORK-01" : "мобильный",
            style: TextStyle(color: Colors.white60)),
        if (isGlitching)
          Padding(
              padding: EdgeInsets.all(20),
              child: Text("ТЫ НЕ ОТВЕТИЛ В ПРОШЛЫЙ РАЗ!",
                  style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold))),
        Spacer(),
        Padding(
            padding: EdgeInsets.symmetric(horizontal: 40, vertical: 40),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              _callButton(Icons.call_end, Colors.red, declineCall),
              _callButton(Icons.call, Colors.green, acceptCall)
            ])),
      ]),
    ]);
  }

  Widget _buildActiveAudio() {
    return Column(children: [
      SizedBox(height: 30),
      Text(formatTime(seconds), style: TextStyle(color: Colors.white54)),
      if (isRecording)
        Padding(
            padding: EdgeInsets.only(top: 8),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(color: Colors.red, shape: BoxShape.circle)),
              SizedBox(width: 6),
              Text("REC", style: TextStyle(color: Colors.red, fontSize: 12))
            ])),
      SizedBox(height: 20),
      CircleAvatar(radius: 80, backgroundImage: AssetImage("assets/john_pork_audio.jpg")),
      SizedBox(height: 20),
      Text("John Pork", style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
      SizedBox(height: 20),
      Container(
          margin: EdgeInsets.symmetric(horizontal: 24),
          padding: EdgeInsets.all(16),
          decoration: BoxDecoration(
              color: Colors.white10,
              borderRadius: BorderRadius.circular(16),
              border: isGlitching ? Border.all(color: Colors.red) : null),
          child: Text(currentPhrase, style: TextStyle(fontSize: 15), textAlign: TextAlign.center)),
      Spacer(),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        _smallButton(Icons.mic, toggleRecording, active: isRecording),
        SizedBox(width: 24),
        _callButton(Icons.call_end, Colors.red, endCall, size: 72),
        SizedBox(width: 24),
        _smallButton(Icons.share, _shareRecording),
      ]),
      SizedBox(height: 30),
    ]);
  }

  Widget _buildActiveVideo() {
    return Stack(children: [
      Positioned.fill(child: Image.asset("assets/john_pork_video.jpg", fit: BoxFit.cover)),
      if (isGlitching) Positioned.fill(child: Container(color: Colors.red.withValues(alpha: 0.4))),
      // PiP реальная камера
      Positioned(
        right: 16,
        top: 16,
        child: GestureDetector(
          onTap: flipCamera,
          child: Container(
            width: 110,
            height: 150,
            decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white30),
                boxShadow: [BoxShadow(blurRadius: 10, color: Colors.black54)]),
            clipBehavior: Clip.antiAlias,
            child: cameraController != null && cameraController!.value.isInitialized
                ? CameraPreview(cameraController!)
                : Center(
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.videocam_off, color: Colors.white54, size: 20),
                    SizedBox(height: 4),
                    Text("Камера", style: TextStyle(fontSize: 10, color: Colors.white54))
                  ])),
          ),
        ),
      ),
      Positioned(
          top: 36,
          left: 16,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text("FaceTime • ${formatTime(seconds)}",
                style: TextStyle(color: Colors.white70, fontSize: 13)),
            if (isRecording)
              Row(children: [
                Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: Colors.red, shape: BoxShape.circle)),
                SizedBox(width: 4),
                Text("REC", style: TextStyle(color: Colors.red, fontSize: 11))
              ]),
            if (isGlitching)
              Text("Я ВИЖУ ТЕБЯ", style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold))
          ])),
      Positioned(
          bottom: 120,
          left: 16,
          right: 16,
          child: Container(
              padding: EdgeInsets.all(12),
              decoration:
                  BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                Icon(Icons.record_voice_over, size: 16, color: Colors.pinkAccent),
                SizedBox(width: 8),
                Expanded(child: Text(currentPhrase, style: TextStyle(fontSize: 13)))
              ]))),
      Positioned(
          bottom: 24,
          left: 0,
          right: 0,
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _smallButton(isRecording ? Icons.stop : Icons.fiber_manual_record, toggleRecording,
                active: isRecording),
            _callButton(Icons.call_end, Colors.red, endCall, size: 64),
            _smallButton(Icons.cameraswitch, flipCamera)
          ])),
    ]);
  }

  Widget _buildEnded() {
    return Center(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(Icons.call_end, size: 64, color: Colors.white24),
      SizedBox(height: 16),
      Text("Вызов завершен", style: TextStyle(fontSize: 22)),
      Text(formatTime(seconds), style: TextStyle(color: Colors.white54)),
      SizedBox(height: 24),
      if (recordingPath != null)
        ElevatedButton.icon(
            icon: Icon(Icons.share),
            label: Text("Поделиться записью"),
            onPressed: _shareRecording),
      SizedBox(height: 16),
      ElevatedButton(
          onPressed: () => setState(() => callState = CallState.idle), child: Text("На главный"))
    ]));
  }

  Widget _callButton(IconData icon, Color color, VoidCallback onTap, {double size = 64}) {
    return GestureDetector(
        onTap: onTap,
        child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Icon(icon, color: Colors.white, size: size * 0.5)));
  }

  Widget _smallButton(IconData icon, VoidCallback onTap, {bool active = false}) {
    return GestureDetector(
        onTap: onTap,
        child: Container(
            width: 48,
            height: 48,
            decoration:
                BoxDecoration(color: active ? Colors.red : Colors.white24, shape: BoxShape.circle),
            child: Icon(icon, color: Colors.white, size: 22)));
  }
}
