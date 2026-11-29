import 'dart:async';
import 'package:flutter/material.dart';
import '../api.dart';
import '../models.dart';
import '../state.dart';
import '../widgets.dart';
import 'chat_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  static const _hint = 'Введи юзернейм человека (от 3 символов), например @ivan';
  final _c = TextEditingController();
  Timer? _d;
  List<Peer> _res = [];
  String _msg = _hint;

  @override
  void dispose() {
    _d?.cancel();
    super.dispose();
  }

  void _changed(String v) {
    _d?.cancel();
    final q = v.trim().replaceFirst('@', '');
    if (q.length < 3) {
      setState(() {
        _res = [];
        _msg = _hint;
      });
      return;
    }
    _d = Timer(const Duration(milliseconds: 400), () async {
      try {
        final r = (await app.searchUser(q)).where((p) => p.name.toLowerCase() != app.meKey).toList();
        if (!mounted) return;
        setState(() {
          _res = r;
          _msg = r.isEmpty ? 'Никого не найдено по «@$q»' : '';
        });
      } on ApiException catch (e) {
        if (mounted) setState(() => _msg = e.message);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final pal = app.pal;
    return Scaffold(
      backgroundColor: pal.sidebarBg,
      appBar: AppHeader(
        leading: IconBtn(icon: Icons.arrow_back_ios_new, size: 20, onTap: () => Navigator.pop(context)),
        title: TextField(
          controller: _c,
          autofocus: true,
          autocorrect: false,
          onChanged: _changed,
          style: TextStyle(color: pal.headerText, fontSize: 17, fontWeight: FontWeight.normal),
          cursorColor: pal.accent,
          decoration: InputDecoration(border: InputBorder.none, hintText: '@username', hintStyle: TextStyle(color: pal.headerSub)),
        ),
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          if (_msg.isNotEmpty)
            Padding(padding: const EdgeInsets.fromLTRB(24, 32, 24, 0), child: Text(_msg, textAlign: TextAlign.center, style: TextStyle(color: pal.textMuted, fontSize: 15, height: 1.5))),
          for (final p in _res)
            InkWell(
              onTap: () {
                app.addChat(p);
                Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => ChatScreen(chatKey: p.name.toLowerCase())));
              },
              child: Container(
                constraints: const BoxConstraints(minHeight: 72),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                child: Row(
                  children: [
                    Avatar(name: p.name, label: p.displayName, v: p.avatarV),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 17, color: pal.text)),
                          const SizedBox(height: 3),
                          Text(p.username.isNotEmpty ? '@${p.username}' : p.name, style: TextStyle(fontSize: 15, color: pal.textMuted)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
