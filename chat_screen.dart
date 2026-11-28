import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import '../api.dart';
import '../models.dart';
import '../state.dart';
import '../util.dart';
import '../widgets.dart';
import 'circle_recorder.dart';
import 'media_bubbles.dart';

class ChatScreen extends StatefulWidget {
  final String chatKey;
  const ChatScreen({super.key, required this.chatKey});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _text = TextEditingController();
  final AudioRecorder _rec = AudioRecorder();
  Msg? _reply;
  bool _recording = false;
  int _recSec = 0;
  Timer? _recTimer;
  StreamSubscription? _ampSub;
  final List<double> _amps = [];
  String? _recPath;

  String get key => widget.chatKey;
  bool get _isGeneral => key == 'general';
  Peer? get _peer => app.users[key];
  String get _title => _isGeneral ? 'Общий чат' : (_peer?.displayName ?? key);

  @override
  void initState() {
    super.initState();
    app.openChat(key);
  }

  @override
  void dispose() {
    app.closeChat(key);
    _recTimer?.cancel();
    _ampSub?.cancel();
    _rec.dispose();
    _text.dispose();
    super.dispose();
  }

  void _snack(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  // ---------------- отправка ----------------
  Future<void> _sendText() async {
    final t = _text.text.trim();
    if (t.isEmpty) return;
    final rt = _reply?.id;
    _text.clear();
    setState(() => _reply = null);
    try {
      await app.sendText(key, t, rt);
    } on ApiException catch (e) {
      _text.text = t;
      _snack(e.message);
    }
  }

  Future<void> _startRec() async {
    try {
      if (!await _rec.hasPermission()) {
        _snack('Нет доступа к микрофону. Разреши в настройках.');
        return;
      }
      final dir = await getTemporaryDirectory();
      _recPath = '${dir.path}/v_${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _rec.start(
        const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 48000, sampleRate: 32000, numChannels: 1),
        path: _recPath!,
      );
      _amps.clear();
      _recSec = 0;
      _ampSub = _rec.onAmplitudeChanged(const Duration(milliseconds: 150)).listen((a) {
        _amps.add(((a.current + 50) / 50 * 100).clamp(0, 100).toDouble());
      });
      _recTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _recSec++);
        if (_recSec >= 240) _stopRec(true);
      });
      setState(() => _recording = true);
    } catch (_) {
      _snack('Не удалось начать запись');
    }
  }

  List<int> _wave() {
    if (_amps.isEmpty) return [];
    const n = 40;
    return List<int>.generate(n, (i) {
      final a = (i * _amps.length / n).floor();
      final b = max(a + 1, ((i + 1) * _amps.length / n).floor());
      final s = _amps.sublist(a, min(b, _amps.length));
      return s.reduce(max).round();
    });
  }

  Future<void> _stopRec(bool send) async {
    if (!_recording) return;
    _recTimer?.cancel();
    await _ampSub?.cancel();
    setState(() => _recording = false);
    final sec = _recSec;
    String? path;
    try {
      path = await _rec.stop();
    } catch (_) {}
    if (path == null) return;
    final file = File(path);
    try {
      if (!send) return;
      if (sec < 1) {
        _snack('Слишком короткое сообщение');
        return;
      }
      final bytes = await file.readAsBytes();
      await app.sendVoice(key, bytes, sec, _wave(), _reply?.id);
      if (mounted) setState(() => _reply = null);
    } on ApiException catch (e) {
      _snack(e.message);
    } catch (_) {
      _snack('Не удалось отправить голосовое');
    } finally {
      file.delete().ignore();
    }
  }

  Future<void> _openCircle() async {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => CircleRecorderScreen(chatKey: key, replyTo: _reply?.id)),
    );
    if (ok == true && mounted) setState(() => _reply = null);
  }

  // ---------------- меню сообщения ----------------
  void _menu(Msg m) {
    final mine = m.from.toLowerCase() == app.meKey;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.reply),
              title: const Text('Ответить'),
              onTap: () {
                Navigator.pop(ctx);
                setState(() => _reply = m);
              },
            ),
            if (m.text.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.copy),
                title: const Text('Копировать'),
                onTap: () {
                  Navigator.pop(ctx);
                  Clipboard.setData(ClipboardData(text: m.text));
                },
              ),
            if (mine)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Удалить'),
                onTap: () async {
                  Navigator.pop(ctx);
                  try {
                    await app.deleteMsg(m.id);
                  } on ApiException catch (e) {
                    _snack(e.message);
                  }
                },
              ),
          ],
        ),
      ),
    );
  }

  // ---------------- вёрстка ----------------
  Widget _dayChip(int ts) => Center(
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(12)),
          child: Text(fmtDay(ts), style: const TextStyle(fontSize: 12)),
        ),
      );

  Widget _bubble(Msg m) {
    final cs = Theme.of(context).colorScheme;
    final mine = m.from.toLowerCase() == app.meKey;
    final circle = m.vnote != null;
    final meta = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(fmtTime(m.ts), style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
        if (mine && !_isGeneral) ...[
          const SizedBox(width: 3),
          Icon(m.read ? Icons.done_all : Icons.done, size: 14, color: m.read ? Colors.blue : cs.onSurfaceVariant),
        ],
      ],
    );
    Widget body;
    if (m.voice != null) {
      body = VoiceBubble(media: m.voice!, mine: mine);
    } else if (circle) {
      body = VNoteBubble(media: m.vnote!);
    } else {
      body = Text(m.text, style: const TextStyle(fontSize: 16));
    }
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_isGeneral && !mine)
          Padding(padding: const EdgeInsets.only(bottom: 2), child: Text(m.fromDisplay, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: cs.primary))),
        if (m.replyTo != null)
          Container(
            margin: const EdgeInsets.only(bottom: 4),
            padding: const EdgeInsets.only(left: 8, top: 2, bottom: 2),
            decoration: BoxDecoration(border: Border(left: BorderSide(color: cs.primary, width: 3))),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${m.replyTo!['from'] ?? ''}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: cs.primary)),
                Text('${m.replyTo!['text'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
              ],
            ),
          ),
        body,
        const SizedBox(height: 2),
        Align(alignment: Alignment.centerRight, child: meta),
      ],
    );
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: () => _menu(m),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 2),
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .8),
          padding: circle ? EdgeInsets.zero : const EdgeInsets.fromLTRB(10, 6, 10, 4),
          decoration: circle
              ? null
              : BoxDecoration(
                  color: mine ? cs.primaryContainer : cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(16),
                    topRight: const Radius.circular(16),
                    bottomLeft: Radius.circular(mine ? 16 : 4),
                    bottomRight: Radius.circular(mine ? 4 : 16),
                  ),
                ),
          child: content,
        ),
      ),
    );
  }

  Widget _replyBar() {
    final cs = Theme.of(context).colorScheme;
    final m = _reply!;
    return Container(
      color: cs.surfaceContainerHighest,
      padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
      child: Row(
        children: [
          Icon(Icons.reply, color: cs.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(m.fromDisplay, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: cs.primary)),
                Text(m.preview, maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => _reply = null)),
        ],
      ),
    );
  }

  Widget _inputBar() {
    final cs = Theme.of(context).colorScheme;
    if (_recording) {
      return Row(
        children: [
          IconButton(icon: const Icon(Icons.delete_outline), color: cs.error, onPressed: () => _stopRec(false)),
          const Icon(Icons.fiber_manual_record, color: Colors.red, size: 14),
          const SizedBox(width: 6),
          Expanded(child: Text(fmtDur(_recSec), style: const TextStyle(fontSize: 16))),
          IconButton.filled(icon: const Icon(Icons.send), onPressed: () => _stopRec(true)),
        ],
      );
    }
    final hasText = _text.text.trim().isNotEmpty;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: TextField(
            controller: _text,
            minLines: 1,
            maxLines: 5,
            maxLength: 2000,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Сообщение',
              counterText: '',
              filled: true,
              fillColor: cs.surfaceContainerHighest,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
            ),
          ),
        ),
        const SizedBox(width: 4),
        if (hasText)
          IconButton.filled(icon: const Icon(Icons.send), onPressed: _sendText)
        else if (!_isGeneral) ...[
          IconButton(icon: const Icon(Icons.videocam_outlined), tooltip: 'Кружок', onPressed: _openCircle),
          IconButton.filled(icon: const Icon(Icons.mic), tooltip: 'Голосовое', onPressed: _startRec),
        ] else
          IconButton.filled(icon: const Icon(Icons.send), onPressed: null),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final list = app.msgs[key] ?? const <Msg>[];
        final peer = _peer;
        final online = app.online.contains(key);
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 0,
            title: Row(
              children: [
                Avatar(name: _isGeneral ? 'general' : (peer?.name ?? key), v: peer?.avatarV ?? 0, size: 38, group: _isGeneral, online: online),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17)),
                      Text(
                        _isGeneral ? 'все участники' : online ? 'в сети' : (peer != null && peer.username.isNotEmpty ? '@${peer.username}' : ''),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.normal, color: online ? const Color(0xFF2ECC71) : null),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              if (!_isGeneral) ...[
                IconButton(icon: const Icon(Icons.call), tooltip: 'Позвонить', onPressed: () => app.call.startCall(peer?.name ?? key, _title, 'audio')),
                IconButton(icon: const Icon(Icons.videocam), tooltip: 'Видеозвонок', onPressed: () => app.call.startCall(peer?.name ?? key, _title, 'video')),
              ],
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: list.isEmpty
                    ? Center(child: Text('Сообщений пока нет', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)))
                    : ListView.builder(
                        reverse: true,
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                        itemCount: list.length,
                        itemBuilder: (ctx, i) {
                          final idx = list.length - 1 - i;
                          final m = list[idx];
                          final newDay = idx == 0 || !sameDay(list[idx - 1].ts, m.ts);
                          return Column(key: ValueKey(m.id), children: [if (newDay) _dayChip(m.ts), _bubble(m)]);
                        },
                      ),
              ),
              if (_reply != null) _replyBar(),
              SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(8, 4, 8, 6), child: _inputBar())),
            ],
          ),
        );
      },
    );
  }
}
