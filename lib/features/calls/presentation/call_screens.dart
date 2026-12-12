import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/call_models.dart';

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
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: active ? Colors.black : Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }

  Widget _switchTile(String label, bool value, ValueChanged<bool> onChanged) {
    return Row(
      children: [
        Text(label, style: const TextStyle(fontSize: 12)),
        const SizedBox(width: 6),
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
        final availableHeight = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : 720.0;
        final availableWidth = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : 720.0;
        final isCompact = availableHeight < 620 || availableWidth < 520;
        final horizontalPadding = availableWidth < 520 ? 16.0 : 24.0;
        final previewWidth = (availableWidth - horizontalPadding * 2)
            .clamp(0.0, 480.0)
            .toDouble();
        final minContentHeight =
            (availableHeight - 32).clamp(0.0, double.infinity).toDouble();

        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: 16,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minContentHeight),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      "JOHN PORK",
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      "ЗВОНИТ • FLUTTER",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: Colors.pinkAccent,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      "v2.0 с камерой и записью",
                      style: TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                    SizedBox(height: isCompact ? 12 : 18),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.white10,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Expanded(child: _tabButton("📞 Аудио", CallType.audio)),
                          Expanded(child: _tabButton("📹 Видео", CallType.video)),
                        ],
                      ),
                    ),
                    SizedBox(height: isCompact ? 12 : 16),
                    Center(
                      child: SizedBox(
                        width: previewWidth,
                        child: AspectRatio(
                          aspectRatio: 16 / 9,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: Image.asset(
                              "assets/john_pork_video.jpg",
                              width: double.infinity,
                              fit: BoxFit.cover,
                              alignment: Alignment.center,
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: isCompact ? 16 : 20),
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: onWaitForCall,
                        child: const Text(
                          "ЖДАТЬ ЗВОНКА",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white12,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: onPlaceCall,
                        child: const Text("ПОЗВОНИТЬ САМОМУ"),
                      ),
                    ),
                    SizedBox(height: isCompact ? 12 : 16),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 16,
                      runSpacing: 8,
                      children: [
                        _switchTile("😱 Страшный", scaryMode, onScaryModeChanged),
                        _switchTile("🔊 Голос", voiceEnabled, onVoiceChanged),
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

  Widget _callButton(IconData icon, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: Icon(icon, color: Colors.white, size: 32),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isVideo = callType == CallType.video;
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableHeight = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : 720.0;
        final compact = availableHeight < 600 || constraints.maxWidth < 360;
        final verticalPadding = compact ? 14.0 : 28.0;
        final avatarRadius =
            (availableHeight * 0.11).clamp(42.0, 64.0).toDouble();
        final minContentHeight = (availableHeight - verticalPadding * 2)
            .clamp(0.0, double.infinity)
            .toDouble();

        return Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF202020), Colors.black],
            ),
          ),
          child: SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: 24,
                vertical: verticalPadding,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: minContentHeight),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          isVideo ? "FaceTime видео..." : "Входящий вызов...",
                          style: const TextStyle(color: Colors.white70),
                          textAlign: TextAlign.center,
                        ),
                        SizedBox(height: compact ? 14 : 24),
                        CircleAvatar(
                          radius: avatarRadius,
                          backgroundColor: Colors.white12,
                          backgroundImage:
                              const AssetImage("assets/john_pork_audio.jpg"),
                        ),
                        SizedBox(height: compact ? 14 : 20),
                        Text(
                          "John Pork",
                          style: TextStyle(
                            fontSize: compact ? 30 : 36,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isVideo ? "FaceTime • +1 (555) PORK-01" : "мобильный",
                          style: const TextStyle(color: Colors.white60),
                          textAlign: TextAlign.center,
                        ),
                        if (isGlitching)
                          const Padding(
                            padding: EdgeInsets.all(20),
                            child: Text(
                              "ТЫ НЕ ОТВЕТИЛ В ПРОШЛЫЙ РАЗ!",
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.red,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        SizedBox(height: compact ? 24 : 48),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _callButton(Icons.call_end, Colors.red, onDecline),
                            _callButton(Icons.call, Colors.green, onAccept),
                          ],
                        ),
                      ],
                    ),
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

  Widget _smallButton(IconData icon, VoidCallback onTap, {bool active = false}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 48,
        height: 48,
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
    return Column(
      children: [
        const SizedBox(height: 30),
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
        const SizedBox(height: 20),
        const CircleAvatar(radius: 80, backgroundImage: AssetImage("assets/john_pork_audio.jpg")),
        const SizedBox(height: 20),
        const Text("John Pork", style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
        const SizedBox(height: 20),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 24),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white10,
            borderRadius: BorderRadius.circular(16),
            border: isGlitching ? Border.all(color: Colors.red) : null,
          ),
          child: Text(
            currentPhrase,
            style: const TextStyle(fontSize: 15),
            textAlign: TextAlign.center,
          ),
        ),
        const Spacer(),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _smallButton(Icons.mic, onToggleRecording, active: isRecording),
            const SizedBox(width: 24),
            _callButton(Icons.call_end, Colors.red, onEndCall, size: 72),
            const SizedBox(width: 24),
            _smallButton(Icons.share, onShareRecording),
          ],
        ),
        const SizedBox(height: 30),
      ],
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

  Widget _smallButton(IconData icon, VoidCallback onTap, {bool active = false}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 48,
        height: 48,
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
    return Stack(
      children: [
        Positioned.fill(
          child: Image.asset("assets/john_pork_video.jpg", fit: BoxFit.cover),
        ),
        if (isGlitching)
          Positioned.fill(
            child: Container(color: Colors.red.withValues(alpha: 0.4)),
          ),
        Positioned(
          right: 16,
          top: 16,
          child: GestureDetector(
            onTap: onFlipCamera,
            child: Container(
              width: 110,
              height: 150,
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white30),
                boxShadow: const [BoxShadow(blurRadius: 10, color: Colors.black54)],
              ),
              clipBehavior: Clip.antiAlias,
              child: cameraController != null && cameraController!.value.isInitialized
                  ? CameraPreview(cameraController!)
                  : Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.videocam_off, color: Colors.white54, size: 20),
                          const SizedBox(height: 4),
                          const Text("Камера", style: TextStyle(fontSize: 10, color: Colors.white54)),
                        ],
                      ),
                    ),
            ),
          ),
        ),
        Positioned(
          top: 36,
          left: 16,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("FaceTime • ${_formatCallTime(seconds)}",
                  style: const TextStyle(color: Colors.white70, fontSize: 13)),
              if (isRecording)
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 4),
                    const Text("REC", style: TextStyle(color: Colors.red, fontSize: 11)),
                  ],
                ),
              if (isGlitching)
                const Text("Я ВИЖУ ТЕБЯ",
                    style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
            ],
          ),
        ),
        Positioned(
          bottom: 120,
          left: 16,
          right: 16,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black54,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(Icons.record_voice_over, size: 16, color: Colors.pinkAccent),
                const SizedBox(width: 8),
                Expanded(child: Text(currentPhrase, style: const TextStyle(fontSize: 13))),
              ],
            ),
          ),
        ),
        Positioned(
          bottom: 24,
          left: 0,
          right: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _smallButton(
                isRecording ? Icons.stop : Icons.fiber_manual_record,
                onToggleRecording,
                active: isRecording,
              ),
              _callButton(Icons.call_end, Colors.red, onEndCall),
              _smallButton(Icons.cameraswitch, onFlipCamera),
            ],
          ),
        ),
      ],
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
