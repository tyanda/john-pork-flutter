import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/call_models.dart';

class PhoneCallShell extends StatelessWidget {
  const PhoneCallShell({super.key, required this.child, this.forcePhoneFrame});

  final Widget child;
  final bool? forcePhoneFrame;

  bool _shouldShowPhoneFrame(double width) {
    if (forcePhoneFrame != null) return forcePhoneFrame!;
    if (kIsWeb) return width >= 600;
    return defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.linux;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final maxHeight = constraints.maxHeight;
        if (!_shouldShowPhoneFrame(maxWidth)) return child;

        const phoneAspectRatio = 9 / 19.5;
        final widthFromHeight =
            (maxHeight - 28).clamp(0.0, double.infinity) * phoneAspectRatio;
        final phoneWidth = math
            .min(430.0, math.min(maxWidth - 32, widthFromHeight))
            .clamp(1.0, 430.0)
            .toDouble();
        final phoneHeight = phoneWidth / phoneAspectRatio;

        return DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.15),
              radius: 1.15,
              colors: [Color(0xFF252832), Color(0xFF090A0D)],
            ),
          ),
          child: Center(
            child: Container(
              width: phoneWidth,
              height: phoneHeight,
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: const Color(0xFF181A20),
                borderRadius: BorderRadius.circular(48),
                border: Border.all(color: const Color(0xFF555A64), width: 1.2),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black87,
                    blurRadius: 34,
                    spreadRadius: 3,
                    offset: Offset(0, 18),
                  ),
                  BoxShadow(color: Color(0x335E6574), blurRadius: 2, spreadRadius: 1),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(40),
                child: ColoredBox(
                  color: Colors.black,
                  child: Column(
                    children: [
                      const _PhoneStatusBar(),
                      Expanded(child: child),
                      const SizedBox(height: 14),
                      Container(
                        width: 104,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                      const SizedBox(height: 7),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PhoneStatusBar extends StatelessWidget {
  const _PhoneStatusBar();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 35,
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Positioned(
            left: 21,
            top: 9,
            child: Text(
              '9:41',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
              ),
            ),
          ),
          Positioned(
            top: 5,
            child: Container(
              width: 82,
              height: 23,
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),
          const Positioned(
            right: 19,
            top: 8,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.signal_cellular_alt, color: Colors.white, size: 14),
                SizedBox(width: 4),
                Icon(Icons.wifi, color: Colors.white, size: 14),
                SizedBox(width: 4),
                Icon(Icons.battery_full, color: Colors.white, size: 17),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class CallIdleScreen extends StatelessWidget {
  const CallIdleScreen({
    super.key,
    required this.callType,
    required this.scaryMode,
    required this.voiceEnabled,
    required this.onCallTypeChanged,
    required this.onWaitForCall,
    required this.onPlaceCall,
    required this.onScaryModeChanged,
    required this.onVoiceChanged,
  });

  final CallType callType;
  final bool scaryMode;
  final bool voiceEnabled;
  final ValueChanged<CallType> onCallTypeChanged;
  final VoidCallback onWaitForCall;
  final VoidCallback onPlaceCall;
  final ValueChanged<bool> onScaryModeChanged;
  final ValueChanged<bool> onVoiceChanged;

  Widget _tabButton(String label, CallType type) {
    final active = callType == type;
    return GestureDetector(
      onTap: () => onCallTypeChanged(type),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: active ? Colors.black : Colors.white70,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }

  Widget _switchTile(String label, bool value, ValueChanged<bool> onChanged) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.white70)),
        const SizedBox(width: 4),
        Switch(
          value: value,
          onChanged: onChanged,
          activeThumbColor: Colors.pinkAccent,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 610 || constraints.maxWidth < 350;
        final previewWidth = math.min(constraints.maxWidth - 44, 230.0).toDouble();
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, compact ? 12 : 20, 20, 18),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: math
                  .max(0, constraints.maxHeight - (compact ? 30 : 38))
                  .toDouble(),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 350),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      children: [
                        const Text(
                          'JOHN PORK',
                          style: TextStyle(
                            fontSize: 25,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2.0,
                          ),
                        ),
                        const SizedBox(height: 3),
                        const Text(
                          'FACETIME • ВИДЕОЗВОНКИ',
                          style: TextStyle(
                            fontSize: 10,
                            color: Colors.white54,
                            letterSpacing: 1.2,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(height: compact ? 14 : 20),
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.white10,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Row(
                            children: [
                              Expanded(child: _tabButton('Аудио', CallType.audio)),
                              Expanded(child: _tabButton('Видео', CallType.video)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: compact ? 14 : 18),
                    SizedBox(
                      width: previewWidth,
                      child: AspectRatio(
                        aspectRatio: 0.78,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(25),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.asset(
                                'assets/john_pork_audio.jpg',
                                fit: BoxFit.cover,
                                alignment: Alignment.topCenter,
                              ),
                              const DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [Colors.transparent, Color(0xAA000000)],
                                    stops: [0.55, 1],
                                  ),
                                ),
                              ),
                              const Positioned(
                                left: 16,
                                right: 16,
                                bottom: 15,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'John Pork',
                                      style: TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    SizedBox(height: 3),
                                    Text(
                                      '+1 (555) PORK-01',
                                      style: TextStyle(color: Colors.white70, fontSize: 11),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: compact ? 14 : 18),
                    Column(
                      children: [
                        SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF32C65A),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: const StadiumBorder(),
                            ),
                            onPressed: onWaitForCall,
                            child: const Text(
                              'ЖДАТЬ ЗВОНКА',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white24),
                              shape: const StadiumBorder(),
                            ),
                            onPressed: onPlaceCall,
                            child: const Text(
                              'ПОЗВОНИТЬ САМОМУ',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: compact ? 10 : 14),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 2,
                      children: [
                        _switchTile('Страшный режим', scaryMode, onScaryModeChanged),
                        _switchTile('Голос', voiceEnabled, onVoiceChanged),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class IncomingCallScreen extends StatelessWidget {
  const IncomingCallScreen({
    super.key,
    required this.callType,
    required this.isGlitching,
    required this.pulseController,
    required this.onDecline,
    required this.onAccept,
  });

  final CallType callType;
  final bool isGlitching;
  final Animation<double> pulseController;
  final VoidCallback onDecline;
  final VoidCallback onAccept;

  Widget _callButton(IconData icon, Color color, String label, VoidCallback onTap) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: color,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 68,
              height: 68,
              child: Icon(icon, color: Colors.white, size: 30),
            ),
          ),
        ),
        const SizedBox(height: 9),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isVideo = callType == CallType.video;
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset('assets/john_pork_audio.jpg', fit: BoxFit.cover),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: 0.25),
                Colors.black.withValues(alpha: 0.48),
                Colors.black.withValues(alpha: 0.92),
              ],
              stops: const [0, 0.48, 1],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 34),
          child: Column(
            children: [
              Text(
                isVideo ? 'ВХОДЯЩИЙ ВИДЕОВЫЗОВ' : 'ВХОДЯЩИЙ АУДИОВЫЗОВ',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 10,
                  letterSpacing: 1.4,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              ScaleTransition(
                scale: Tween<double>(begin: 0.97, end: 1.03).animate(
                  CurvedAnimation(parent: pulseController, curve: Curves.easeInOut),
                ),
                child: Container(
                  width: 116,
                  height: 116,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white54, width: 2),
                    boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 24)],
                    image: const DecorationImage(
                      image: AssetImage('assets/john_pork_audio.jpg'),
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              const Text(
                'John Pork',
                style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 5),
              Text(
                isVideo ? 'FaceTime • +1 (555) PORK-01' : 'Мобильный вызов',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
                textAlign: TextAlign.center,
              ),
              if (isGlitching)
                const Padding(
                  padding: EdgeInsets.only(top: 18),
                  child: Text(
                    'ТЫ НЕ ОТВЕТИЛ В ПРОШЛЫЙ РАЗ!',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
                  ),
                ),
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _callButton(Icons.call_end, const Color(0xFFFF453A), 'Отклонить', onDecline),
                  _callButton(Icons.call, const Color(0xFF30D158), 'Принять', onAccept),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class ActiveAudioCallScreen extends StatelessWidget {
  const ActiveAudioCallScreen({
    super.key,
    required this.seconds,
    required this.isRecording,
    required this.isGlitching,
    required this.currentPhrase,
    required this.onToggleRecording,
    required this.onEndCall,
    required this.onShareRecording,
  });

  final int seconds;
  final bool isRecording;
  final bool isGlitching;
  final String currentPhrase;
  final VoidCallback onToggleRecording;
  final VoidCallback onEndCall;
  final VoidCallback onShareRecording;

  Widget _callButton(IconData icon, Color color, VoidCallback onTap, {double size = 64}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: Icon(icon, color: Colors.white, size: size * 0.5),
      ),
    );
  }

  Widget _smallButton(IconData icon, VoidCallback onTap, {bool active = false, double size = 48}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: active ? Colors.red : Colors.white24,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 22),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 440 || constraints.maxWidth < 260;
        final avatarRadius = compact ? 52.0 : 80.0;
        final spacing = compact ? 9.0 : 20.0;
        final controlSize = compact ? 40.0 : 48.0;
        final endCallSize = compact ? 58.0 : 72.0;
        final controlGap = compact ? 10.0 : 24.0;
        return Column(
      children: [
        SizedBox(height: compact ? 8 : 30),
        Text(_formatCallTime(seconds), style: const TextStyle(color: Colors.white54)),
        if (isRecording)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
                const Text("REC", style: TextStyle(color: Colors.red, fontSize: 12)),
              ],
            ),
          ),
        SizedBox(height: spacing),
        CircleAvatar(radius: avatarRadius, backgroundImage: const AssetImage("assets/john_pork_audio.jpg")),
        SizedBox(height: spacing),
        Text("John Pork", style: TextStyle(fontSize: compact ? 22 : 26, fontWeight: FontWeight.bold)),
        SizedBox(height: spacing),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 24),
          padding: EdgeInsets.all(compact ? 10 : 16),
          decoration: BoxDecoration(
            color: Colors.white10,
            borderRadius: BorderRadius.circular(16),
            border: isGlitching ? Border.all(color: Colors.red) : null,
          ),
          child: Text(
            currentPhrase,
            style: TextStyle(fontSize: compact ? 13 : 15),
            textAlign: TextAlign.center,
          ),
        ),
        const Spacer(),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _smallButton(Icons.mic, onToggleRecording, active: isRecording, size: controlSize),
            SizedBox(width: controlGap),
            _callButton(Icons.call_end, Colors.red, onEndCall, size: endCallSize),
            SizedBox(width: controlGap),
            _smallButton(Icons.share, onShareRecording, size: controlSize),
          ],
        ),
        SizedBox(height: compact ? 12 : 30),
      ],
        );
      },
    );
  }
}

class ActiveVideoCallScreen extends StatelessWidget {
  const ActiveVideoCallScreen({
    super.key,
    required this.seconds,
    required this.isRecording,
    required this.isGlitching,
    required this.currentPhrase,
    required this.cameraController,
    required this.onToggleRecording,
    required this.onEndCall,
    required this.onFlipCamera,
  });

  final int seconds;
  final bool isRecording;
  final bool isGlitching;
  final String currentPhrase;
  final CameraController? cameraController;
  final VoidCallback onToggleRecording;
  final VoidCallback onEndCall;
  final VoidCallback onFlipCamera;

  Widget _roundButton(IconData icon, VoidCallback onTap, {Color color = const Color(0x55303030), double size = 54}) {
    return Material(
      color: color,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(width: size, height: size, child: Icon(icon, color: Colors.white, size: 23)),
      ),
    );
  }

  Widget _cameraTile(BuildContext context) {
    final controller = cameraController;
    return GestureDetector(
      onTap: onFlipCamera,
      child: Container(
        width: 104,
        height: 144,
        decoration: BoxDecoration(
          color: const Color(0xFF24262B),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white70, width: 1.2),
          boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 16, offset: Offset(0, 5))],
        ),
        clipBehavior: Clip.antiAlias,
        child: controller != null && controller.value.isInitialized
            ? LayoutBuilder(
                builder: (context, constraints) {
                  final previewAspectRatio = controller.value.aspectRatio;
                  final previewWidth = constraints.maxWidth;
                  final previewHeight = previewWidth / previewAspectRatio;
                  return FittedBox(
                    fit: BoxFit.cover,
                    clipBehavior: Clip.hardEdge,
                    child: SizedBox(
                      width: previewWidth,
                      height: previewHeight,
                      child: CameraPreview(controller),
                    ),
                  );
                },
              )
            : const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.person, color: Colors.white54, size: 32),
                    SizedBox(height: 6),
                    Text('Моё видео', style: TextStyle(color: Colors.white70, fontSize: 10)),
                  ],
                ),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 260;
        final sideInset = compact ? 8.0 : 16.0;
        final panelPadding = compact ? 8.0 : 18.0;
        final smallButtonSize = compact ? 40.0 : 54.0;
        final endButtonSize = compact ? 52.0 : 64.0;
        return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset('assets/john_pork_audio.jpg', fit: BoxFit.cover),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x44000000), Colors.transparent, Color(0xDD000000)],
              stops: [0, 0.42, 1],
            ),
          ),
        ),
        if (isGlitching) ColoredBox(color: Colors.redAccent.withValues(alpha: 0.28)),
        Positioned(
          left: 20,
          top: 22,
          right: 132,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'John Pork',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Text(
                'FaceTime • ${_formatCallTime(seconds)}',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              if (isRecording)
                const Padding(
                  padding: EdgeInsets.only(top: 7),
                  child: Row(
                    children: [
                      Icon(Icons.fiber_manual_record, color: Colors.red, size: 10),
                      SizedBox(width: 5),
                      Text('REC', style: TextStyle(color: Colors.red, fontSize: 10, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              if (isGlitching)
                const Text('Я ВИЖУ ТЕБЯ', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
            ],
          ),
        ),
        Positioned(top: 18, right: 14, child: _cameraTile(context)),
        if (currentPhrase.isNotEmpty)
          Positioned(
            left: sideInset,
            right: sideInset,
            bottom: compact ? 104 : 118,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.58),
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
              ),
              child: Text(
                currentPhrase,
                style: const TextStyle(fontSize: 12, color: Colors.white),
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        Positioned(
          left: sideInset,
          right: sideInset,
          bottom: 22,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: panelPadding, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xCC202126),
              borderRadius: BorderRadius.circular(34),
              border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _roundButton(
                  isRecording ? Icons.stop : Icons.fiber_manual_record,
                  onToggleRecording,
                  color: isRecording ? const Color(0xFFFF453A) : const Color(0x55404040),
                  size: smallButtonSize,
                ),
                _roundButton(Icons.call_end, onEndCall, color: const Color(0xFFFF453A), size: endButtonSize),
                _roundButton(Icons.cameraswitch, onFlipCamera, size: smallButtonSize),
              ],
            ),
          ),
        ),
      ],
        );
      },
    );
  }
}

class EndedCallScreen extends StatelessWidget {
  const EndedCallScreen({
    super.key,
    required this.seconds,
    required this.hasRecording,
    required this.onShareRecording,
    required this.onReturnHome,
  });

  final int seconds;
  final bool hasRecording;
  final VoidCallback onShareRecording;
  final VoidCallback onReturnHome;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.call_end, size: 64, color: Colors.white24),
          const SizedBox(height: 16),
          const Text("Вызов завершен", style: TextStyle(fontSize: 22)),
          Text(_formatCallTime(seconds), style: const TextStyle(color: Colors.white54)),
          const SizedBox(height: 24),
          if (hasRecording)
            ElevatedButton.icon(
              icon: const Icon(Icons.share),
              label: const Text("Поделиться записью"),
              onPressed: onShareRecording,
            ),
          const SizedBox(height: 16),
          ElevatedButton(onPressed: onReturnHome, child: const Text("На главный")),
        ],
      ),
    );
  }
}

String _formatCallTime(int seconds) {
  final minutes = seconds ~/ 60;
  final remainder = seconds % 60;
  return "${minutes.toString().padLeft(2, '0')}:${remainder.toString().padLeft(2, '0')}";
}
