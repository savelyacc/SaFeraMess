import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'api.dart';

enum CallPhase { idle, calling, incoming, connecting, active }

/// Звонки по WebRTC. Формат сигналов совпадает с веб-версией:
/// {type: offer|answer, sdp: {type, sdp}}, {type: ice, candidate}, {type: cam, off}.
class CallManager extends ChangeNotifier {
  final Api api;
  CallManager(this.api);

  void Function(String)? onNotice;

  CallPhase phase = CallPhase.idle;
  String? callId, peer, peerDisplay;
  String kind = 'audio';
  bool isCaller = false, mic = true, camOn = true, speaker = false, peerCamOff = false;
  String status = '';
  int seconds = 0;

  final RTCVideoRenderer localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer remoteRenderer = RTCVideoRenderer();

  RTCPeerConnection? _pc;
  MediaStream? _local;
  final List<Map<String, dynamic>> _queue = [];
  bool _hasRemote = false, _restarted = false, _relay = false, _inited = false;
  List<Map<String, dynamic>> _ice = [
    {'urls': 'stun:stun.l.google.com:19302'}
  ];
  Timer? _tick, _watch, _ring;

  Future<void> init() async {
    if (_inited) return;
    _inited = true;
    await localRenderer.initialize();
    await remoteRenderer.initialize();
  }

  // ------------ публичные действия ------------
  Future<void> startCall(String to, String display, String k) async {
    if (phase != CallPhase.idle) return;
    peer = to;
    peerDisplay = display;
    kind = k;
    isCaller = true;
    mic = true;
    peerCamOff = false;
    _restarted = false;
    phase = CallPhase.calling;
    status = 'Звоним…';
    notifyListeners();
    try {
      await _loadIce();
      await _getLocal();
      await _applySpeaker(k == 'video');
      final r = await api.post('/api/call/invite', {'to': to, 'kind': k});
      final id = r['callId'].toString();
      if (phase == CallPhase.idle) {
        // пока готовили камеру, пользователь уже бросил трубку
        unawaited(api.post('/api/call/end', {'callId': id}).then((_) {}, onError: (_) {}));
        return;
      }
      callId = id;
    } catch (e) {
      await _finish(e is ApiException ? e.message : 'Не удалось позвонить: нет доступа к микрофону/камере?');
    }
  }

  Future<void> accept() async {
    if (phase != CallPhase.incoming) return;
    _ring?.cancel();
    phase = CallPhase.connecting;
    status = 'Соединение…';
    notifyListeners();
    try {
      await _loadIce();
      await _getLocal();
      await _applySpeaker(kind == 'video');
      await _createPc();
      await api.post('/api/call/accept', {'callId': callId});
    } catch (e) {
      final id = callId;
      if (id != null) unawaited(api.post('/api/call/reject', {'callId': id}).then((_) {}, onError: (_) {}));
      await _finish(e is ApiException ? e.message : 'Не удалось ответить: нет доступа к микрофону/камере?');
    }
  }

  Future<void> reject() async {
    final id = callId;
    if (id != null) unawaited(api.post('/api/call/reject', {'callId': id}).then((_) {}, onError: (_) {}));
    await _finish(null);
  }

  Future<void> hangup() async {
    final id = callId;
    if (id != null) unawaited(api.post('/api/call/end', {'callId': id}).then((_) {}, onError: (_) {}));
    await _finish(null);
  }

  Future<void> reset() => _finish(null);

  void toggleMic() {
    mic = !mic;
    _local?.getAudioTracks().forEach((t) => t.enabled = mic);
    notifyListeners();
  }

  void toggleCam() {
    camOn = !camOn;
    _local?.getVideoTracks().forEach((t) => t.enabled = camOn);
    _signal({'type': 'cam', 'off': !camOn});
    notifyListeners();
  }

  Future<void> switchCam() async {
    final t = _local?.getVideoTracks();
    if (t != null && t.isNotEmpty) {
      try {
        await Helper.switchCamera(t.first);
      } catch (_) {}
    }
  }

  Future<void> toggleSpeaker() async {
    await _applySpeaker(!speaker);
    notifyListeners();
  }

  // ------------ события сервера ------------
  Future<void> handleEvent(Map<String, dynamic> ev) async {
    final id = ev['callId']?.toString();
    switch (ev['type']) {
      case 'call-incoming':
        _onIncoming(ev);
        break;
      case 'call-accepted':
        if (id == callId && isCaller && phase != CallPhase.idle) {
          phase = CallPhase.connecting;
          status = 'Соединение…';
          notifyListeners();
          try {
            await _createPc();
            await _makeOffer();
          } catch (_) {
            await _finish('Ошибка соединения');
          }
        }
        break;
      case 'call-end':
        if (id != null && id == callId) {
          final wasIncoming = phase == CallPhase.incoming;
          const m = {
            'rejected': 'Звонок отклонён',
            'timeout': 'Нет ответа',
            'ended': 'Звонок завершён',
            'peer-offline': 'Собеседник отключился',
          };
          var text = m[ev['reason']] ?? 'Звонок завершён';
          if (wasIncoming && ev['reason'] == 'timeout') text = 'Пропущенный звонок от ${peerDisplay ?? peer}';
          await _finish(text);
        }
        break;
      case 'signal':
        if (id != null && id == callId && ev['data'] is Map) {
          try {
            await _onSignal(Map<String, dynamic>.from(ev['data'] as Map));
          } catch (_) {}
        }
        break;
    }
  }

  void _onIncoming(Map<String, dynamic> ev) {
    final id = ev['callId'].toString();
    if (phase != CallPhase.idle) {
      unawaited(api.post('/api/call/reject', {'callId': id}).then((_) {}, onError: (_) {}));
      return;
    }
    callId = id;
    peer = ev['from'] as String;
    peerDisplay = (ev['fromDisplay'] ?? ev['from']) as String;
    kind = ev['kind'] == 'video' ? 'video' : 'audio';
    isCaller = false;
    mic = true;
    peerCamOff = false;
    _restarted = false;
    phase = CallPhase.incoming;
    status = kind == 'video' ? 'Входящий видеозвонок' : 'Входящий звонок';
    HapticFeedback.vibrate();
    _ring?.cancel();
    _ring = Timer.periodic(const Duration(milliseconds: 1500), (_) => HapticFeedback.vibrate());
    notifyListeners();
  }

  Future<void> _onSignal(Map<String, dynamic> d) async {
    final type = d['type'];
    if (type == 'cam') {
      peerCamOff = d['off'] == true;
      notifyListeners();
      return;
    }
    if (_pc == null && type == 'offer') await _createPc();
    final pc = _pc;
    if (pc == null) return;
    if (type == 'offer' || type == 'answer') {
      final s = Map<String, dynamic>.from(d['sdp'] as Map);
      await pc.setRemoteDescription(RTCSessionDescription(s['sdp'] as String?, s['type'] as String?));
      _hasRemote = true;
      await _flushQueue();
      if (type == 'offer') {
        final a = await pc.createAnswer();
        await pc.setLocalDescription(a);
        await _signal({'type': 'answer', 'sdp': {'type': a.type, 'sdp': a.sdp}});
      }
    } else if (type == 'ice') {
      final c = Map<String, dynamic>.from(d['candidate'] as Map);
      if (_hasRemote) {
        await _addCandidate(c);
      } else {
        _queue.add(c);
      }
    }
  }

  Future<void> _flushQueue() async {
    final q = List<Map<String, dynamic>>.from(_queue);
    _queue.clear();
    for (final c in q) {
      await _addCandidate(c);
    }
  }

  Future<void> _addCandidate(Map<String, dynamic> c) async {
    try {
      await _pc?.addCandidate(RTCIceCandidate(
        c['candidate'] as String?,
        c['sdpMid'] as String?,
        (c['sdpMLineIndex'] as num?)?.toInt(),
      ));
    } catch (_) {}
  }

  // ------------ WebRTC ------------
  Future<void> _loadIce() async {
    try {
      final r = await api.get('/api/ice');
      final l = (r['iceServers'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      if (l.isNotEmpty) {
        _ice = l;
        _relay = r['relay'] == true;
      }
    } catch (_) {}
  }

  Future<void> _getLocal() async {
    final video = kind == 'video';
    _local = await navigator.mediaDevices.getUserMedia({
      'audio': true,
      'video': video ? {'facingMode': 'user'} : false,
    });
    localRenderer.srcObject = _local;
    camOn = video;
  }

  Future<void> _createPc() async {
    final pc = await createPeerConnection({'iceServers': _ice, 'sdpSemantics': 'unified-plan'});
    _pc = pc;
    _hasRemote = false;
    _queue.clear();
    pc.onIceCandidate = (c) {
      final s = c.candidate;
      if (s == null || s.isEmpty) return;
      _signal({'type': 'ice', 'candidate': c.toMap()});
    };
    pc.onTrack = (e) {
      if (e.streams.isNotEmpty) {
        remoteRenderer.srcObject = e.streams[0];
        notifyListeners();
      }
    };
    pc.onConnectionState = (s) => _onConn(pc, s);
    for (final t in _local!.getTracks()) {
      await pc.addTrack(t, _local!);
    }
  }

  Future<void> _makeOffer({bool restart = false}) async {
    try {
      final pc = _pc;
      if (pc == null) return;
      final o = await pc.createOffer(restart ? {'iceRestart': true} : <String, dynamic>{});
      await pc.setLocalDescription(o);
      await _signal({'type': 'offer', 'sdp': {'type': o.type, 'sdp': o.sdp}});
    } catch (_) {
      status = 'Ошибка соединения';
      notifyListeners();
    }
  }

  void _onConn(RTCPeerConnection pc, RTCPeerConnectionState s) {
    if (pc != _pc) return;
    switch (s) {
      case RTCPeerConnectionState.RTCPeerConnectionStateConnected:
        _watch?.cancel();
        _setActive();
        break;
      case RTCPeerConnectionState.RTCPeerConnectionStateConnecting:
        _watch?.cancel();
        _watch = Timer(const Duration(seconds: 15), () {
          if (_pc == pc && phase != CallPhase.active) {
            status = _relay ? 'Долго соединяемся…' : 'Не соединяется: на сервере нет TURN';
            notifyListeners();
          }
        });
        break;
      case RTCPeerConnectionState.RTCPeerConnectionStateFailed:
        if (isCaller && !_restarted) {
          _restarted = true;
          status = 'Переподключение…';
          _makeOffer(restart: true);
        } else {
          status = _relay ? 'Ошибка соединения' : 'Нет связи: на сервере не настроен TURN';
        }
        notifyListeners();
        break;
      case RTCPeerConnectionState.RTCPeerConnectionStateDisconnected:
        status = 'Связь прервалась…';
        notifyListeners();
        break;
      default:
        break;
    }
  }

  void _setActive() {
    if (phase == CallPhase.active) return;
    phase = CallPhase.active;
    status = '';
    seconds = 0;
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      seconds++;
      notifyListeners();
    });
    WakelockPlus.enable();
    notifyListeners();
  }

  Future<void> _signal(Map<String, dynamic> data) async {
    final id = callId;
    if (id == null) return;
    try {
      await api.post('/api/signal', {'callId': id, 'data': data});
    } catch (_) {}
  }

  Future<void> _applySpeaker(bool on) async {
    speaker = on;
    try {
      await Helper.setSpeakerphoneOn(on);
    } catch (_) {}
  }

  Future<void> _finish(String? notice) async {
    _tick?.cancel();
    _watch?.cancel();
    _ring?.cancel();
    final pc = _pc;
    _pc = null;
    try {
      await pc?.close();
    } catch (_) {}
    try {
      _local?.getTracks().forEach((t) => t.stop());
      await _local?.dispose();
    } catch (_) {}
    _local = null;
    localRenderer.srcObject = null;
    remoteRenderer.srcObject = null;
    callId = null;
    peer = null;
    peerDisplay = null;
    phase = CallPhase.idle;
    seconds = 0;
    status = '';
    _queue.clear();
    _hasRemote = false;
    try {
      await Helper.setSpeakerphoneOn(false);
    } catch (_) {}
    WakelockPlus.disable();
    notifyListeners();
    if (notice != null) onNotice?.call(notice);
  }
}
