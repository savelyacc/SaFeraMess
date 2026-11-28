import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import '../api.dart';
import '../state.dart';
import '../util.dart';

/// Запись кружка: до 60 секунд, видео ~480p с ограничением битрейта (сервер принимает до 7,5 МБ).
class CircleRecorderScreen extends StatefulWidget {
  final String chatKey;
  final int? replyTo;
  const CircleRecorderScreen({super.key, required this.chatKey, this.replyTo});
  @override
  State<CircleRecorderScreen> createState() => _CircleRecorderScreenState();
}

class _CircleRecorderScreenState extends State<CircleRecorderScreen> {
  static const int maxSec = 60;
  List<CameraDescription> _cams = [];
  int _idx = 0;
  CameraController? _c;
  bool _recording = false, _busy = false;
  int _sec = 0;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _t?.cancel();
    _c?.dispose();
    super.dispose();
  }

  void _fail(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
    Navigator.pop(context, false);
  }

  Future<void> _init() async {
    try {
      _cams = await availableCameras();
      if (_cams.isEmpty) throw Exception('no camera');
      final f = _cams.indexWhere((c) => c.lensDirection == CameraLensDirection.front);
      _idx = f >= 0 ? f : 0;
      await _setup();
    } catch (_) {
      _fail('Камера недоступна. Проверь разрешения для приложения.');
    }
  }

  Future<void> _setup() async {
    final old = _c;
    setState(() => _c = null);
    await old?.dispose();
    final c = CameraController(
      _cams[_idx],
      ResolutionPreset.medium,
      enableAudio: true,
      fps: 24,
      videoBitrate: 800000,
      audioBitrate: 64000,
    );
    await c.initialize();
    if (!mounted) {
      await c.dispose();
      return;
    }
    setState(() => _c = c);
  }

  Future<void> _flip() async {
    if (_recording || _busy || _cams.length < 2) return;
    _idx = (_idx + 1) % _cams.length;
    try {
      await _setup();
    } catch (_) {
      _fail('Не удалось переключить камеру');
    }
  }

  Future<void> _start() async {
    final c = _c;
    if (c == null || _recording || _busy) return;
    try {
      await c.startVideoRecording();
      _sec = 0;
      _t = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _sec++);
        if (_sec >= maxSec) _stop(true);
      });
      setState(() => _recording = true);
    } catch (_) {
      _fail('Не удалось начать запись');
    }
  }

  Future<void> _stop(bool send) async {
    final c = _c;
    if (c == null || !_recording) return;
    _t?.cancel();
    setState(() {
      _recording = false;
      _busy = true;
    });
    XFile? f;
    try {
      f = await c.stopVideoRecording();
    } catch (_) {}
    final sec = max(1, _sec);
    if (f == null || !send) {
      if (f != null) File(f.path).delete().ignore();
      if (mounted) Navigator.pop(context, false);
      return;
    }
    try {
      final bytes = await File(f.path).readAsBytes();
      await app.sendVNote(widget.chatKey, bytes, sec, widget.replyTo);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Не удалось отправить кружок')));
      }
    } finally {
      File(f.path).delete().ignore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final size = min(MediaQuery.of(context).size.width * .78, 320.0);
    Widget preview;
    if (c != null && c.value.isInitialized && c.value.previewSize != null) {
      final ps = c.value.previewSize!;
      preview = ClipOval(
        child: SizedBox(
          width: size,
          height: size,
          child: FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(width: ps.height, height: ps.width, child: CameraPreview(c)),
          ),
        ),
      );
    } else {
      preview = Container(width: size, height: size, decoration: const BoxDecoration(color: Colors.black26, shape: BoxShape.circle), child: const Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(width: size + 14, height: size + 14),
                preview,
                SizedBox(
                  width: size + 12,
                  height: size + 12,
                  child: CircularProgressIndicator(value: _recording ? _sec / maxSec : 0, strokeWidth: 4, color: Colors.redAccent, backgroundColor: Colors.transparent),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              _busy ? 'Отправляем…' : _recording ? fmtDur(_sec) : 'Нажми красную кнопку, чтобы начать',
              style: const TextStyle(color: Colors.white, fontSize: 17),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton.filledTonal(
                  iconSize: 28,
                  onPressed: _busy ? null : () => _recording ? _stop(false) : Navigator.pop(context, false),
                  icon: const Icon(Icons.close),
                ),
                const SizedBox(width: 32),
                SizedBox(
                  width: 76,
                  height: 76,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: Colors.red, shape: const CircleBorder(), padding: EdgeInsets.zero),
                    onPressed: _busy || c == null ? null : (_recording ? () => _stop(true) : _start),
                    child: _busy
                        ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Icon(_recording ? Icons.arrow_upward : Icons.fiber_manual_record, color: Colors.white, size: 34),
                  ),
                ),
                const SizedBox(width: 32),
                IconButton.filledTonal(
                  iconSize: 28,
                  onPressed: (_recording || _busy || _cams.length < 2) ? null : _flip,
                  icon: const Icon(Icons.cameraswitch),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
