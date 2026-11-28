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
  final _c = TextEditingController();
  Timer? _d;
  List<Peer> _res = [];
  String _msg = 'Введи юзернейм друга (минимум 3 символа)';
  bool _busy = false;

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
        _msg = 'Введи юзернейм друга (минимум 3 символа)';
      });
      return;
    }
    _d = Timer(const Duration(milliseconds: 400), () async {
      setState(() => _busy = true);
      try {
        final r = await app.searchUser(q);
        if (!mounted) return;
        setState(() {
          _res = r;
          _msg = r.isEmpty ? 'Никого не нашли' : '';
        });
      } on ApiException catch (e) {
        if (mounted) setState(() => _msg = e.message);
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _c,
          autofocus: true,
          autocorrect: false,
          onChanged: _changed,
          decoration: const InputDecoration(hintText: '@username', border: InputBorder.none),
        ),
        actions: [if (_busy) const Padding(padding: EdgeInsets.all(16), child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)))],
      ),
      body: ListView(
        children: [
          if (_msg.isNotEmpty)
            Padding(padding: const EdgeInsets.all(24), child: Text(_msg, textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))),
          for (final p in _res)
            ListTile(
              leading: Avatar(name: p.name, v: p.avatarV),
              title: Text(p.displayName),
              subtitle: Text(p.username.isNotEmpty ? '@${p.username}' : p.name),
              onTap: () {
                app.addChat(p);
                Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => ChatScreen(chatKey: p.name.toLowerCase())));
              },
            ),
        ],
      ),
    );
  }
}
