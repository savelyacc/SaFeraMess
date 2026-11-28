import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

const defaultServer = 'https://Savel.fxtun.ru';

class ApiException implements Exception {
  final String message;
  final int status;
  ApiException(this.message, [this.status = 0]);
  @override
  String toString() => message;
}

class Api {
  String base = defaultServer;
  String? token;
  void Function()? onUnauthorized;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  Uri _uri(String path, [Map<String, String>? q]) =>
      Uri.parse('$base$path').replace(queryParameters: q);

  dynamic _handle(http.Response r) {
    dynamic data;
    try {
      data = r.body.isEmpty ? <String, dynamic>{} : jsonDecode(utf8.decode(r.bodyBytes));
    } catch (_) {
      data = <String, dynamic>{};
    }
    if (r.statusCode == 401 && token != null) {
      onUnauthorized?.call();
      throw ApiException('Нужно войти заново', 401);
    }
    if (r.statusCode >= 400) {
      final msg = (data is Map && data['error'] is String) ? data['error'] as String : 'Ошибка ${r.statusCode}';
      throw ApiException(msg, r.statusCode);
    }
    return data;
  }

  Future<dynamic> get(String path, [Map<String, String>? q]) async {
    try {
      final r = await http.get(_uri(path, q), headers: _headers).timeout(const Duration(seconds: 20));
      return _handle(r);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw ApiException('Сервер не отвечает');
    } catch (_) {
      throw ApiException('Нет связи с сервером');
    }
  }

  Future<dynamic> post(String path, [Map<String, dynamic>? body, Duration timeout = const Duration(seconds: 20)]) async {
    try {
      final r = await http
          .post(_uri(path), headers: _headers, body: jsonEncode(body ?? <String, dynamic>{}))
          .timeout(timeout);
      return _handle(r);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw ApiException('Сервер не отвечает');
    } catch (_) {
      throw ApiException('Нет связи с сервером');
    }
  }

  String avatarUrl(String name, int v) => '$base/api/avatar/${Uri.encodeComponent(name)}?v=$v';
  String voiceUrl(String file) => '$base/api/voice/$file?token=${Uri.encodeQueryComponent(token ?? '')}';
}

/// Постоянное SSE-соединение с автопереподключением.
class EventStream {
  final Api api;
  final void Function(Map<String, dynamic>) onEvent;
  final void Function(bool) onState;
  http.Client? _client;
  bool _stop = false;
  bool _running = false;

  EventStream(this.api, this.onEvent, this.onState);

  Future<void> start() async {
    if (_running) return;
    _running = true;
    _stop = false;
    while (!_stop) {
      final client = http.Client();
      _client = client;
      DateTime lastRx = DateTime.now();
      final watchdog = Timer.periodic(const Duration(seconds: 10), (_) {
        // keep-alive приходит каждые 25 с; тишина дольше 60 с = соединение умерло
        if (DateTime.now().difference(lastRx).inSeconds > 60) client.close();
      });
      try {
        final req = http.Request('GET', Uri.parse('${api.base}/api/stream'));
        req.headers['Authorization'] = 'Bearer ${api.token}';
        req.headers['Accept'] = 'text/event-stream';
        req.headers['Cache-Control'] = 'no-cache';
        final resp = await client.send(req).timeout(const Duration(seconds: 20));
        if (resp.statusCode == 401) {
          watchdog.cancel();
          client.close();
          _running = false;
          api.onUnauthorized?.call();
          return;
        }
        if (resp.statusCode != 200) throw Exception('status ${resp.statusCode}');
        onState(true);
        var buf = '';
        await for (final chunk in resp.stream.transform(utf8.decoder)) {
          lastRx = DateTime.now();
          buf += chunk;
          int i;
          while ((i = buf.indexOf('\n\n')) >= 0) {
            final block = buf.substring(0, i);
            buf = buf.substring(i + 2);
            final data = block
                .split('\n')
                .where((l) => l.startsWith('data:'))
                .map((l) => l.substring(5).trimLeft())
                .join('\n');
            if (data.isEmpty) continue;
            try {
              final j = jsonDecode(data);
              if (j is Map<String, dynamic>) onEvent(j);
            } catch (_) {}
          }
        }
      } catch (_) {}
      watchdog.cancel();
      client.close();
      if (_stop) break;
      onState(false);
      await Future.delayed(const Duration(seconds: 3));
    }
    _running = false;
  }

  void stop() {
    _stop = true;
    _client?.close();
  }
}
