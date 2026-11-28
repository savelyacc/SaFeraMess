class Peer {
  final String name;
  String displayName;
  String username;
  String about;
  String phone;
  int avatarV;

  Peer({
    required this.name,
    String? displayName,
    this.username = '',
    this.about = '',
    this.phone = '',
    this.avatarV = 0,
  }) : displayName = (displayName == null || displayName.isEmpty) ? name : displayName;

  factory Peer.fromJson(Map<String, dynamic> j) => Peer(
        name: j['name'] as String,
        displayName: j['displayName'] as String?,
        username: (j['username'] ?? '') as String,
        about: (j['about'] ?? '') as String,
        phone: (j['phone'] ?? '') as String,
        avatarV: ((j['avatarV'] ?? 0) as num).toInt(),
      );
}

class Media {
  final String file;
  final int dur;
  final String mime;
  final List<int> wave;
  Media({required this.file, required this.dur, required this.mime, this.wave = const []});

  factory Media.fromJson(Map<String, dynamic> j) => Media(
        file: j['file'] as String,
        dur: ((j['dur'] ?? 1) as num).toInt(),
        mime: (j['mime'] ?? '') as String,
        wave: ((j['wave'] as List?) ?? const []).map((e) => (e as num).toInt()).toList(),
      );
}

class Msg {
  final int id;
  final String from;
  final String fromDisplay;
  final String? to;
  final String text;
  final int ts;
  final Map<String, dynamic>? replyTo;
  final Media? voice;
  final Media? vnote;
  bool read;

  Msg({
    required this.id,
    required this.from,
    required this.fromDisplay,
    required this.to,
    required this.text,
    required this.ts,
    this.replyTo,
    this.voice,
    this.vnote,
    this.read = false,
  });

  factory Msg.fromJson(Map<String, dynamic> j) => Msg(
        id: (j['id'] as num).toInt(),
        from: j['from'] as String,
        fromDisplay: (j['fromDisplay'] ?? j['from']) as String,
        to: j['to'] as String?,
        text: (j['text'] ?? '') as String,
        ts: (j['ts'] as num).toInt(),
        replyTo: j['replyTo'] is Map ? Map<String, dynamic>.from(j['replyTo'] as Map) : null,
        voice: j['voice'] is Map ? Media.fromJson(Map<String, dynamic>.from(j['voice'] as Map)) : null,
        vnote: j['vnote'] is Map ? Media.fromJson(Map<String, dynamic>.from(j['vnote'] as Map)) : null,
        read: j['read'] == true,
      );

  String get preview => vnote != null ? '🎥 Видеосообщение' : voice != null ? '🎤 Голосовое сообщение' : text;
}
