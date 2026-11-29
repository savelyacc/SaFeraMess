import 'package:flutter/material.dart';
import '../models.dart';
import '../state.dart';
import '../widgets.dart';
import 'chat_screen.dart';
import 'profile_screen.dart';
import 'search_screen.dart';

class ChatsScreen extends StatelessWidget {
  const ChatsScreen({super.key});

  void _open(BuildContext c, String key) =>
      Navigator.push(c, MaterialPageRoute(builder: (_) => ChatScreen(chatKey: key)));

  Widget _item(BuildContext context, String key, String title, Widget avatar) {
    final pal = app.pal;
    final last = (app.msgs[key] ?? const <Msg>[]).lastOrNull;
    final n = app.unread[key] ?? 0;
    var sub = '';
    if (last != null) {
      final mine = last.from.toLowerCase() == app.meKey;
      sub = (mine ? 'Вы: ' : (key == 'general' ? '${last.fromDisplay}: ' : '')) + last.preview;
    }
    return Column(
      children: [
        InkWell(
          onTap: () => _open(context, key),
          child: Container(
            constraints: const BoxConstraints(minHeight: 72),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            child: Row(
              children: [
                avatar,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 17, color: pal.text)),
                      const SizedBox(height: 3),
                      Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, color: pal.textMuted)),
                    ],
                  ),
                ),
                if (n > 0)
                  Container(
                    margin: const EdgeInsets.only(left: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    constraints: const BoxConstraints(minWidth: 22),
                    decoration: BoxDecoration(color: pal.accent, borderRadius: BorderRadius.circular(12)),
                    child: Text('$n', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
              ],
            ),
          ),
        ),
        Padding(padding: const EdgeInsets.only(left: 82), child: Divider(height: 1, thickness: 1, color: pal.border)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final pal = app.pal;
        final list = app.sortedChats;
        return Scaffold(
          backgroundColor: pal.sidebarBg,
          appBar: AppHeader(
            title: Row(
              children: [
                const Text('Чаты'),
                if (!app.connected)
                  Padding(
                    padding: const EdgeInsets.only(left: 10),
                    child: Text('подключение…', style: TextStyle(fontSize: 13, fontWeight: FontWeight.normal, color: pal.headerSub)),
                  ),
              ],
            ),
            actions: [
              IconBtn(icon: Icons.search, tooltip: 'Поиск', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SearchScreen()))),
              InkResponse(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen())),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Avatar(name: app.me ?? '?', label: app.profile?.displayName, v: app.profile?.avatarV ?? 0, size: 32, round: true),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: EdgeInsets.zero,
            children: [
              _item(context, 'general', 'Общий чат', const Avatar(name: 'general', group: true)),
              for (final p in list)
                _item(context, p.name.toLowerCase(), p.displayName,
                    Avatar(name: p.name, label: p.displayName, v: p.avatarV, online: app.online.contains(p.name.toLowerCase()))),
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text('Нажми 🔍 и найди друга по @юзернейму',
                      textAlign: TextAlign.center, style: TextStyle(color: pal.textMuted, fontSize: 15, height: 1.5)),
                ),
            ],
          ),
        );
      },
    );
  }
}
