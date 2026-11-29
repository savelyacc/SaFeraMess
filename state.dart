import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api.dart';
import 'call.dart';
import 'models.dart';
import 'theme.dart';

final app = AppState();

class AppState extends ChangeNotifier {
  final Api api = Api();
  late final CallManager call = CallManager(api);

  String? me;
  Peer? profile;
  bool ready = false;
  bool connected = false;
  bool paused = false;

  final List<Peer> chats = [];
  final Map<String, Peer> users = {}; // ключ — ник в нижнем регистре
  final Map<String, List<Msg>> msgs = {}; // ключ — 'general' или ник в нижнем регистре
  final Map<String, int> unread = {};
  final Map<String, int> lastTs = {};
  Set<String> online = {};

  // оформление (как на сайте: chat_theme / chat_wall / chat_pattern)
  String themeId = 'light', wallId = 'none', patternId = 'none';
  Pal get pal => palettes.firstWhere((p) => p.id == themeId, orElse: () => palLight);
  Future<void> setTheme(String v) async {
    themeId = v;
    await _p?.setString('chat_theme', v);
    notifyListeners();
  }

  Future<void> setWall(String v) async {
    wallId = v;
    await _p?.setString('chat_wall', v);
    notifyListeners();
  }

  Future<void> setPattern(String v) async {
    patternId = v;
    await _p?.setString('chat_pattern', v);
    notifyListeners();
  }
  String? openKey;

  EventStream? _es;
  SharedPreferences? _p;
  bool _wasDown = false;

  bool get loggedIn => me != null && api.token != null;
  String get meKey => (me ?? '').toLowerCase();

  Future<void> init() async {
    _p = await SharedPreferences.getInstance();
    api.base = _p!.getString('server') ?? defaultServer;
    api.token = _p!.getString('token');
    me = _p!.getString('name');
    themeId = _p!.getString('chat_theme') ?? 'light';
    wallId = _p!.getString('chat_wall') ?? 'none';
    patternId = _p!.getString('chat_pattern') ?? 'none';
    api.onUnauthorized = () => logout();
    await call.init();
    if (loggedIn) _start();
    ready = true;
    notifyListeners();
  }

  // ---------------- авторизация ----------------
  Future<Map<String, dynamic>> fetchConfig() async =>
      Map<String, dynamic>.from(await api.get('/api/config') as Map);

  Future<void> setServer(String url) async {
    var u = url.trim();
    if (u.isEmpty) u = defaultServer;
    if (!u.startsWith('http://') && !u.startsWith('https://')) u = 'https://$u';
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    api.base = u;
    await _p?.setString('server', u);
    notifyListeners();
  }

  Future<void> _setAuth(Map d) async {
    api.token = d['token'] as String;
    me = d['name'] as String;
    await _p!.setString('token', api.token!);
    await _p!.setString('name', me!);
    _start();
    notifyListeners();
  }

  Future<void> login(String name, String pw) async =>
      _setAuth(await api.post('/api/login', {'name': name, 'password': pw}) as Map);

  Future<void> registerPlain(String name, String pw, String invite) async =>
      _setAuth(await api.post('/api/register', {'name': name, 'password': pw, 'invite': invite}) as Map);

  /// возвращает через сколько секунд можно запросить код повторно
  Future<int> registerStart(String name, String pw, String invite, String email) async {
    final r = await api.post(
        '/api/register/start', {'name': name, 'password': pw, 'invite': invite, 'email': email}) as Map;
    return ((r['retryIn'] ?? 60) as num).toInt();
  }

  Future<void> registerVerify(String email, String code) async =>
      _setAuth(await api.post('/api/register/verify', {'email': email, 'code': code}) as Map);

  Future<void> logout() async {
    _es?.stop();
    _es = null;
    api.token = null;
    me = null;
    profile = null;
    chats.clear();
    users.clear();
    msgs.clear();
    unread.clear();
    lastTs.clear();
    online = {};
    openKey = null;
    connected = false;
    await _p?.remove('token');
    await _p?.remove('name');
    await call.reset();
    notifyListeners();
  }

  // ---------------- загрузка данных ----------------
  void _start() {
    _es?.stop();
    _es = EventStream(api, _onEvent, (ok) {
      if (connected == ok) return;
      connected = ok;
      if (!ok) {
        _wasDown = true;
      } else if (_wasDown) {
        _wasDown = false;
        _resync();
      }
      notifyListeners();
    });
    _es!.start();
    unawaited(loadMe());
    unawaited(loadChats());
  }

  void _resync() {
    unawaited(loadChats());
    final k = openKey;
    if (k != null) unawaited(loadHistory(k));
  }

  void onLifecycle(AppLifecycleState s) {
    if (s == AppLifecycleState.paused) {
      paused = true;
    } else if (s == AppLifecycleState.resumed) {
      paused = false;
      if (loggedIn) {
        _start();
        final k = openKey;
        if (k != null) unawaited(markRead(k));
      }
    }
  }

  Future<void> loadMe() async {
    try {
      final j = Map<String, dynamic>.from(await api.get('/api/me') as Map);
      profile = Peer.fromJson(j);
      notifyListeners();
    } catch (_) {}
  }

  String peerName(String key) => users[key]?.name ?? key;

  Future<void> loadChats() async {
    try {
      final list = (await api.get('/api/chats') as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      final fresh = <Peer>[];
      for (final j in list) {
        final p = Peer.fromJson(j);
        final k = p.name.toLowerCase();
        users[k] = p;
        lastTs[k] = ((j['t'] ?? 0) as num).toInt();
        fresh.add(p);
      }
      for (final old in chats) {
        if (!fresh.any((p) => p.name.toLowerCase() == old.name.toLowerCase())) fresh.add(old);
      }
      chats
        ..clear()
        ..addAll(fresh);
      notifyListeners();
      await Future.wait(chats.take(30).map((p) => loadHistory(p.name.toLowerCase()).catchError((_) {})));
      await loadHistory('general').catchError((_) {});
    } catch (_) {}
  }

  Future<void> loadHistory(String key) async {
    final w = key == 'general' ? 'general' : peerName(key);
    final list = (await api.get('/api/history', {'with': w}) as List)
        .map((e) => Msg.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    msgs[key] = list;
    if (list.isNotEmpty) lastTs[key] = list.last.ts;
    if (key != 'general') {
      unread[key] = list.where((m) => m.from.toLowerCase() == key && !m.read).length;
    }
    notifyListeners();
  }

  List<Peer> get sortedChats {
    final l = List<Peer>.from(chats);
    l.sort((a, b) => (lastTs[b.name.toLowerCase()] ?? 0).compareTo(lastTs[a.name.toLowerCase()] ?? 0));
    return l;
  }

  void addChat(Peer p) {
    final k = p.name.toLowerCase();
    users[k] = p;
    if (!chats.any((c) => c.name.toLowerCase() == k)) chats.insert(0, p);
    notifyListeners();
  }

  // ---------------- открытый чат ----------------
  Future<void> openChat(String key) async {
    openKey = key;
    unread[key] = 0;
    notifyListeners();
    try {
      await loadHistory(key);
      await markRead(key);
    } catch (_) {}
  }

  void closeChat(String key) {
    if (openKey == key) openKey = null;
  }

  Future<void> markRead(String key) async {
    if (key == 'general') return;
    unread[key] = 0;
    for (final m in msgs[key] ?? <Msg>[]) {
      if (m.from.toLowerCase() == key) m.read = true;
    }
    notifyListeners();
    try {
      await api.post('/api/read', {'with': peerName(key)});
    } catch (_) {}
  }

  // ---------------- отправка ----------------
  Future<void> sendText(String key, String text, int? replyTo) async {
    await api.post('/api/send', {
      'to': key == 'general' ? null : peerName(key),
      'text': text,
      if (replyTo != null) 'replyTo': replyTo,
    });
  }

  Future<void> deleteMsg(int id) async => api.post('/api/delete', {'id': id});

  Future<void> sendVoice(String key, Uint8List bytes, int dur, List<int> wave, int? replyTo) async {
    if (bytes.length > 2200000) throw ApiException('Голосовое слишком длинное');
    await api.post(
        '/api/voice',
        {
          'to': peerName(key),
          'audio': 'data:audio/mp4;base64,${base64Encode(bytes)}',
          'dur': dur,
          'wave': wave,
          if (replyTo != null) 'replyTo': replyTo,
        },
        const Duration(seconds: 90));
  }

  Future<void> sendVNote(String key, Uint8List bytes, int dur, int? replyTo) async {
    if (bytes.length > 7400000) throw ApiException('Видео слишком длинное');
    await api.post(
        '/api/vnote',
        {
          'to': peerName(key),
          'audio': 'data:video/mp4;base64,${base64Encode(bytes)}',
          'dur': dur,
          if (replyTo != null) 'replyTo': replyTo,
        },
        const Duration(seconds: 180));
  }

  // ---------------- профиль ----------------
  Future<void> saveProfile(String displayName, String username, String about, String phone) async {
    await api.post('/api/profile', {'displayName': displayName, 'username': username, 'about': about, 'phone': phone});
    await loadMe();
  }

  Future<void> uploadAvatar(Uint8List jpg) async {
    await api.post('/api/avatar', {'avatar': 'data:image/jpeg;base64,${base64Encode(jpg)}'}, const Duration(seconds: 60));
    await loadMe();
  }

  Future<List<Peer>> searchUser(String q) async {
    final l = await api.get('/api/search', {'q': q}) as List;
    return l.map((e) => Peer.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  // ---------------- события сервера ----------------
  void _onEvent(Map<String, dynamic> ev) {
    switch (ev['type']) {
      case 'msg':
        _onMsg(ev);
        break;
      case 'delete':
        final id = (ev['id'] as num).toInt();
        for (final l in msgs.values) {
          l.removeWhere((m) => m.id == id);
        }
        notifyListeners();
        break;
      case 'read':
        final by = (ev['by'] as String).toLowerCase();
        for (final m in msgs[by] ?? <Msg>[]) {
          if (m.from.toLowerCase() == meKey) m.read = true;
        }
        notifyListeners();
        break;
      case 'online':
        online = ((ev['users'] as List?) ?? const []).map((e) => (e as String).toLowerCase()).toSet();
        notifyListeners();
        break;
      case 'profile':
        final k = (ev['name'] as String).toLowerCase();
        final p = users[k];
        if (p != null) {
          p.displayName = (ev['displayName'] as String?)?.isNotEmpty == true ? ev['displayName'] as String : p.name;
          p.username = (ev['username'] ?? '') as String;
          p.about = (ev['about'] ?? '') as String;
          p.phone = (ev['phone'] ?? '') as String;
        }
        if (k == meKey) unawaited(loadMe());
        notifyListeners();
        break;
      case 'avatar':
        final k = (ev['name'] as String).toLowerCase();
        final v = ((ev['v'] ?? 0) as num).toInt();
        users[k]?.avatarV = v;
        if (k == meKey) profile?.avatarV = v;
        notifyListeners();
        break;
      case 'call-incoming':
      case 'call-accepted':
      case 'call-end':
      case 'signal':
        unawaited(call.handleEvent(ev));
        break;
    }
  }

  void _onMsg(Map<String, dynamic> ev) {
    final m = Msg.fromJson(ev);
    final mine = m.from.toLowerCase() == meKey;
    final key = m.to == null ? 'general' : (mine ? m.to!.toLowerCase() : m.from.toLowerCase());
    final list = msgs.putIfAbsent(key, () => []);
    if (list.any((x) => x.id == m.id)) return;
    list.add(m);
    lastTs[key] = m.ts;
    if (key != 'general' && !users.containsKey(key)) {
      final other = mine ? m.to! : m.from;
      addChat(Peer(name: other, displayName: mine ? other : m.fromDisplay));
      unawaited(loadChats());
    } else if (key != 'general' && !chats.any((c) => c.name.toLowerCase() == key)) {
      addChat(users[key]!);
    }
    if (!mine) {
      if (openKey == key && !paused) {
        unawaited(markRead(key));
      } else {
        unread[key] = (unread[key] ?? 0) + 1;
      }
    }
    notifyListeners();
  }
}
