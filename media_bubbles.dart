import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../models.dart';
import '../state.dart';
import '../util.dart';

/// Голосовое сообщение: кнопка play/pause + волна + длительность.
class VoiceBubble extends StatefulWidget {
  final Media media;
  final bool mine;
  const VoiceBubble({super.key, required this.media, required this.mine});
  @override
  State<VoiceBubble> createState() => _VoiceBubbleState();
}

class _VoiceBubbleState extends State<VoiceBubble> {
  static _VoiceBubbleState? _active;
  final AudioPlayer _pl = AudioPlayer();
  bool _playing = false, _started = false;
  Duration _pos = Duration.zero;
  Duration? _total;
  final List<StreamSubscription> _subs = [];

  @override
  void initState() {
    super.initState();
    _subs.add(_pl.onPositionChanged.listen((d) {
      if (mounted) setState(() => _pos = d);
    }));
    _subs.add(_pl.onDurationChanged.listen((d) {
      if (mounted) setState(() => _total = d);
    }));
    _subs.add(_pl.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() {
          _playing = false;
          _started = false;
          _pos = Duration.zero;
        });
      }
    }));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    if (_active == this) _active = null;
    _pl.dispose();
    super.dispose();
  }

  Future<void> _pause() async {
    await _pl.pause();
    if (mounted) setState(() => _playing = false);
  }

  Future<void> _toggle() async {
    if (_playing) {
      await _pause();
      return;
    }
    if (_active != null && _active != this) await _active!._pause();
    _active = this;
    try {
      if (_started) {
        await _pl.resume();
      } else {
        await _pl.play(UrlSource(app.api.voiceUrl(widget.media.file)));
        _started = true;
      }
      if (mounted) setState(() => _playing = true);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Не удалось воспроизвести')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final totalSec = (_total?.inMilliseconds ?? widget.media.dur * 1000) / 1000.0;
    final frac = totalSec > 0 ? (_pos.inMilliseconds / 1000.0 / totalSec).clamp(0.0, 1.0) : 0.0;
    final wave = widget.media.wave.isNotEmpty ? widget.media.wave : List<int>.generate(32, (i) => 25 + (i * 37 % 55));
    final shown = _playing || _pos > Duration.zero ? _pos.inSeconds : widget.media.dur;
    return SizedBox(
      width: 230,
      child: Row(
        children: [
          InkWell(
            customBorder: const CircleBorder(),
            onTap: _toggle,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: cs.primary, shape: BoxShape.circle),
              child: Icon(_playing ? Icons.pause : Icons.play_arrow, color: cs.onPrimary),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 28,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      for (var i = 0; i < wave.length; i++)
                        Expanded(
                          child: Center(
                            child: Container(
                              width: 3,
                              height: 4 + wave[i] / 100 * 22,
                              decoration: BoxDecoration(
                                color: (i / wave.length) <= frac ? cs.primary : cs.onSurface.withOpacity(.28),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Text(fmtDur(shown), style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Кружок: круглое видео, запускается по тапу.
class VNoteBubble extends StatefulWidget {
  final Media media;
  const VNoteBubble({super.key, required this.media});
  @override
  State<VNoteBubble> createState() => _VNoteBubbleState();
}

class _VNoteBubbleState extends State<VNoteBubble> {
  static _VNoteBubbleState? _active;
  VideoPlayerController? _c;
  bool _loading = false;
  static const double _size = 200;

  @override
  void dispose() {
    if (_active == this) _active = null;
    _c?.removeListener(_tick);
    _c?.dispose();
    super.dispose();
  }

  void _tick() {
    if (mounted) setState(() {});
  }

  Future<void> _pause() async {
    await _c?.pause();
    if (mounted) setState(() {});
  }

  Future<void> _tap() async {
    if (_loading) return;
    if (_c == null) {
      setState(() => _loading = true);
      try {
        final c = VideoPlayerController.networkUrl(
          Uri.parse(app.api.voiceUrl(widget.media.file)),
          httpHeaders: {'Authorization': 'Bearer ${app.api.token}'},
        );
        await c.initialize();
        c.addListener(_tick);
        _c = c;
      } catch (_) {
        if (mounted) {
          setState(() => _loading = false);
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Не удалось загрузить кружок')));
        }
        return;
      }
      if (mounted) setState(() => _loading = false);
    }
    final c = _c!;
    if (c.value.isPlaying) {
      await c.pause();
    } else {
      if (_active != null && _active != this) await _active!._pause();
      _active = this;
      if (c.value.duration > Duration.zero && c.value.position >= c.value.duration) await c.seekTo(Duration.zero);
      await c.play();
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final ready = c != null && c.value.isInitialized;
    final playing = ready && c.value.isPlaying;
    var frac = 0.0;
    var left = widget.media.dur;
    if (ready && c.value.duration.inMilliseconds > 0) {
      frac = (c.value.position.inMilliseconds / c.value.duration.inMilliseconds).clamp(0.0, 1.0);
      left = ((c.value.duration - c.value.position).inMilliseconds / 1000).ceil();
    }
    return GestureDetector(
      onTap: _tap,
      child: SizedBox(
        width: _size,
        height: _size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            ClipOval(
              child: Container(
                width: _size,
                height: _size,
                color: Colors.black87,
                child: ready
                    ? FittedBox(
                        fit: BoxFit.cover,
                        child: SizedBox(width: c.value.size.width, height: c.value.size.height, child: VideoPlayer(c)),
                      )
                    : null,
              ),
            ),
            if (playing || frac > 0)
              SizedBox(
                width: _size,
                height: _size,
                child: CircularProgressIndicator(value: frac, strokeWidth: 3, color: Colors.white, backgroundColor: Colors.transparent),
              ),
            if (_loading)
              const CircularProgressIndicator(color: Colors.white)
            else if (!playing)
              const Icon(Icons.play_circle_fill, color: Colors.white70, size: 54),
            Positioned(
              left: 12,
              top: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(10)),
                child: Text(fmtDur(left), style: const TextStyle(color: Colors.white, fontSize: 12)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
