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
import '../theme.dart';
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
  Widget _datePill(int ts) => Center(
        child: Container(
          margin: const EdgeInsets.fromLTRB(0, 10, 0, 6),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
          decoration: BoxDecoration(color: const Color(0x4D000000), borderRadius: BorderRadius.circular(14)),
          child: Text(fmtDay(ts), style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500)),
        ),
      );

  Widget _bubble(Msg m, Msg? prev, Msg? next) {
    final pal = app.pal;
    final mine = m.from.toLowerCase() == app.meKey;
    final newGroup = prev == null || prev.from != m.from || !sameDay(prev.ts, m.ts);
    final tail = next == null || next.from != m.from || !sameDay(next.ts, m.ts);
    final isCircle = m.vnote != null;
    final showTicks = mine && !_isGeneral;

    const r = Radius.circular(18), t = Radius.circular(6);
    final radius = BorderRadius.only(
      topLeft: r,
      topRight: r,
      bottomLeft: (!mine && tail) ? t : r,
      bottomRight: (mine && tail) ? t : r,
    );

    Widget meta({bool onVideo = false}) {
      final timeColor = onVideo ? Colors.white : (mine ? pal.timeMine : pal.time);
      final child = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(fmtTime(m.ts), style: TextStyle(fontSize: 11, height: 14 / 11, color: timeColor)),
          if (showTicks) ...[
            const SizedBox(width: 3),
            Icon(m.read ? Icons.done_all : Icons.done, size: 14, color: m.read ? const Color(0xFF34A8F0) : (onVideo ? Colors.white : pal.timeMine.withAlpha(190))),
          ],
        ],
      );
      if (!onVideo) return child;
      return Container(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1), decoration: BoxDecoration(color: const Color(0x73000000), borderRadius: BorderRadius.circular(10)), child: child);
    }

    final children = <Widget>[];
    if (_isGeneral && !mine) {
      children.add(Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: Text(m.fromDisplay, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: nameColor(m.from))),
      ));
    }
    if (m.replyTo != null) {
      final accent = mine ? pal.tick : pal.accent;
      children.add(Container(
        margin: const EdgeInsets.fromLTRB(0, 2, 0, 4),
        padding: const EdgeInsets.fromLTRB(8, 3, 8, 3),
        decoration: BoxDecoration(
          color: mine ? pal.quoteMine : pal.quoteOther,
          border: Border(left: BorderSide(color: accent, width: 2)),
          borderRadius: const BorderRadius.only(topLeft: Radius.circular(4), bottomLeft: Radius.circular(4), topRight: Radius.circular(6), bottomRight: Radius.circular(6)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${m.replyTo!['from'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: accent)),
            Text('${m.replyTo!['text'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: pal.textMuted)),
          ],
        ),
      ));
    }

    if (m.voice != null) {
      children.add(VoiceBubble(media: m.voice!, mine: mine));
      children.add(Align(alignment: Alignment.centerRight, child: meta()));
    } else if (isCircle) {
      children.add(Stack(children: [
        VNoteBubble(media: m.vnote!),
        Positioned(right: 8, bottom: 8, child: meta(onVideo: true)),
      ]));
    } else {
      final spacer = showTicks ? 62.0 : 44.0;
      children.add(Stack(children: [
        Text.rich(
          TextSpan(children: [
            TextSpan(text: m.text),
            WidgetSpan(alignment: PlaceholderAlignment.bottom, child: SizedBox(width: spacer, height: 14)),
          ]),
          style: TextStyle(fontSize: 16, height: 1.35, color: pal.text),
        ),
        Positioned(right: 0, bottom: 0, child: meta()),
      ]));
    }

    return Padding(
      padding: EdgeInsets.only(top: newGroup ? 8 : 0, bottom: 2),
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: GestureDetector(
          onLongPress: () => _menu(m),
          child: Container(
            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .78),
            padding: isCircle ? EdgeInsets.zero : const EdgeInsets.fromLTRB(12, 6, 12, 6),
            decoration: isCircle
                ? null
                : BoxDecoration(
                    color: mine ? pal.msgMineBg : pal.msgBg,
                    borderRadius: radius,
                    boxShadow: const [BoxShadow(color: Color(0x21000000), offset: Offset(0, 1), blurRadius: 1)],
                  ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: children),
          ),
        ),
      ),
    );
  }

  Widget _replyBar() {
    final pal = app.pal;
    final m = _reply!;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8),
      padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
      decoration: BoxDecoration(
        color: pal.sidebarBg,
        border: Border(left: BorderSide(color: pal.accent, width: 3)),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(m.fromDisplay, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: pal.accent)),
                Text(m.preview, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: pal.textMuted)),
              ],
            ),
          ),
          IconBtn(icon: Icons.close, color: pal.textMuted, onTap: () => setState(() => _reply = null)),
        ],
      ),
    );
  }

  Widget _roundBtn(IconData icon, VoidCallback? onTap, {Color? bg}) {
    final pal = app.pal;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: bg ?? pal.accent,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [BoxShadow(color: Color(0x40000000), offset: Offset(0, 1), blurRadius: 3)],
        ),
        child: Icon(icon, color: Colors.white, size: 24),
      ),
    );
  }

  Widget _inputBar() {
    final pal = app.pal;
    final shadow = const [BoxShadow(color: Color(0x2E000000), offset: Offset(0, 1), blurRadius: 2)];
    if (_recording) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: BoxDecoration(color: pal.sidebarBg, borderRadius: BorderRadius.circular(24), boxShadow: shadow),
              child: Row(
                children: [
                  const Icon(Icons.fiber_manual_record, color: Color(0xFFE53935), size: 14),
                  const SizedBox(width: 10),
                  Text(fmtDur(_recSec), style: TextStyle(fontSize: 16, color: pal.text)),
                  const Spacer(),
                  GestureDetector(
                    onTap: () => _stopRec(false),
                    child: Text('Отмена', style: TextStyle(fontSize: 15, color: pal.accent, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          _roundBtn(Icons.arrow_upward, () => _stopRec(true)),
        ],
      );
    }
    final hasText = _text.text.trim().isNotEmpty;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), boxShadow: shadow),
            child: TextField(
              controller: _text,
              minLines: 1,
              maxLines: 5,
              maxLength: 2000,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
              style: TextStyle(fontSize: 16, color: pal.text),
              cursorColor: pal.accent,
              decoration: InputDecoration(
                hintText: 'Сообщение',
                hintStyle: TextStyle(color: pal.textMuted),
                counterText: '',
                filled: true,
                fillColor: pal.sidebarBg,
                contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
              ),
            ),
          ),
        ),
        if (!_isGeneral && !hasText) IconBtn(icon: Icons.motion_photos_on_outlined, size: 26, color: pal.textMuted, tooltip: 'Кружок', onTap: _openCircle),
        const SizedBox(width: 2),
        if (hasText || _isGeneral) _roundBtn(Icons.arrow_upward, hasText ? _sendText : null) else _roundBtn(Icons.mic_none, _startRec),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final pal = app.pal;
        final list = app.msgs[key] ?? const <Msg>[];
        final peer = _peer;
        final online = app.online.contains(key);
        final status = _isGeneral ? 'все участники' : online ? 'в сети' : (peer != null && peer.username.isNotEmpty ? '@${peer.username}' : '');
        return Scaffold(
          backgroundColor: pal.chatBg,
          appBar: AppHeader(
            leading: IconBtn(icon: Icons.arrow_back_ios_new, size: 20, onTap: () => Navigator.pop(context)),
            title: Row(
              children: [
                Avatar(name: _isGeneral ? 'general' : (peer?.name ?? key), label: peer?.displayName, v: peer?.avatarV ?? 0, size: 40, group: _isGeneral),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, height: 1.2)),
                      if (status.isNotEmpty)
                        Text(status, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.normal, height: 1.2, color: online ? pal.accent : pal.headerSub)),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              if (!_isGeneral) ...[
                IconBtn(icon: Icons.call_outlined, tooltip: 'Позвонить', onTap: () => app.call.startCall(peer?.name ?? key, _title, 'audio')),
                IconBtn(icon: Icons.videocam_outlined, size: 25, tooltip: 'Видеозвонок', onTap: () => app.call.startCall(peer?.name ?? key, _title, 'video')),
              ],
            ],
          ),
          body: ChatBg(
            pal: pal,
            wallId: app.wallId,
            patternId: app.patternId,
            child: Column(
              children: [
                Expanded(
                  child: list.isEmpty
                      ? Center(child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6), decoration: BoxDecoration(color: const Color(0x4D000000), borderRadius: BorderRadius.circular(14)), child: const Text('Сообщений пока нет', style: TextStyle(color: Colors.white, fontSize: 13))))
                      : ListView.builder(
                          reverse: true,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          itemCount: list.length,
                          itemBuilder: (ctx, i) {
                            final idx = list.length - 1 - i;
                            final m = list[idx];
                            final prev = idx > 0 ? list[idx - 1] : null;
                            final next = idx < list.length - 1 ? list[idx + 1] : null;
                            final newDay = prev == null || !sameDay(prev.ts, m.ts);
                            return Column(key: ValueKey(m.id), crossAxisAlignment: CrossAxisAlignment.stretch, children: [if (newDay) _datePill(m.ts), _bubble(m, prev, next)]);
                          },
                        ),
                ),
                if (_reply != null) _replyBar(),
                SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(8, 6, 8, 6), child: _inputBar())),
              ],
            ),
          ),
        );
      },
    );
  }
}
