import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../call.dart';
import '../state.dart';
import '../util.dart';
import '../widgets.dart';

class CallOverlay extends StatelessWidget {
  const CallOverlay({super.key});

  Widget _btn(IconData icon, VoidCallback onTap, {Color bg = Colors.white24, Color fg = Colors.white, bool off = false}) {
    return InkResponse(
      onTap: onTap,
      child: Container(
        width: 62,
        height: 62,
        decoration: BoxDecoration(color: off ? Colors.white : bg, shape: BoxShape.circle),
        child: Icon(icon, color: off ? Colors.black87 : fg, size: 28),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = app.call;
    final key = (c.peer ?? '').toLowerCase();
    final peer = app.users[key];
    final incoming = c.phase == CallPhase.incoming;
    final video = c.kind == 'video';
    final active = c.phase == CallPhase.active;
    final showRemoteVideo = video && c.remoteRenderer.srcObject != null && !c.peerCamOff && (active || c.phase == CallPhase.connecting);
    final sub = incoming
        ? c.status
        : active
            ? (c.status.isNotEmpty ? c.status : fmtDur(c.seconds))
            : c.status;

    return Material(
      color: Colors.transparent,
      child: Container(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1F1B3A), Color(0xFF0D0C14)])),
        child: Stack(
        fit: StackFit.expand,
        children: [
          if (showRemoteVideo) RTCVideoView(c.remoteRenderer, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover),
          SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 40),
                if (!showRemoteVideo) ...[
                  const SizedBox(height: 40),
                  Container(decoration: const BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x736C5CE7), blurRadius: 40, offset: Offset(0, 10))]), child: Avatar(name: peer?.name ?? c.peer ?? '?', label: peer?.displayName, v: peer?.avatarV ?? 0, size: 170, round: true)),
                ],
                const SizedBox(height: 16),
                Text(c.peerDisplay ?? c.peer ?? '', style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w600, shadows: [Shadow(blurRadius: 6, color: Colors.black54)])),
                const SizedBox(height: 6),
                Text(sub, style: const TextStyle(color: Colors.white70, fontSize: 16, shadows: [Shadow(blurRadius: 6, color: Colors.black54)])),
                if (c.peerCamOff && video && active)
                  const Padding(padding: EdgeInsets.only(top: 6), child: Text('Камера собеседника выключена', style: TextStyle(color: Colors.white54, fontSize: 13))),
                const Spacer(),
                if (incoming)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 48),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        Column(children: [_btn(Icons.call_end, c.reject, bg: Colors.red), const SizedBox(height: 6), const Text('Отклонить', style: TextStyle(color: Colors.white70))]),
                        Column(children: [_btn(video ? Icons.videocam : Icons.call, c.accept, bg: const Color(0xFF2ECC71)), const SizedBox(height: 6), const Text('Принять', style: TextStyle(color: Colors.white70))]),
                      ],
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(bottom: 40),
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 18,
                      runSpacing: 16,
                      children: [
                        _btn(c.mic ? Icons.mic : Icons.mic_off, c.toggleMic, off: !c.mic),
                        if (video) _btn(c.camOn ? Icons.videocam : Icons.videocam_off, c.toggleCam, off: !c.camOn),
                        if (video) _btn(Icons.cameraswitch, c.switchCam),
                        _btn(c.speaker ? Icons.volume_up : Icons.hearing, c.toggleSpeaker, off: c.speaker && !video),
                        _btn(Icons.call_end, c.hangup, bg: Colors.red),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (video && !incoming && c.localRenderer.srcObject != null && c.camOn)
            Positioned(
              right: 16,
              top: MediaQuery.of(context).padding.top + 16,
              width: 100,
              height: 140,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: RTCVideoView(c.localRenderer, mirror: true, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover),
              ),
            ),
        ],
      ),
      ),
    );
  }
}
