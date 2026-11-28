import 'package:flutter/material.dart';
import '../models.dart';
import '../state.dart';
import '../util.dart';
import '../widgets.dart';
import 'chat_screen.dart';
import 'profile_screen.dart';
import 'search_screen.dart';

class ChatsScreen extends StatelessWidget {
  const ChatsScreen({super.key});

  void _open(BuildContext c, String key) =>
      Navigator.push(c, MaterialPageRoute(builder: (_) => ChatScreen(chatKey: key)));

  Widget _tile(BuildContext context, String key, String title, Widget avatar) {
    final cs = Theme.of(context).colorScheme;
    final last = (app.msgs[key] ?? const <Msg>[]).lastOrNull;
    final n = app.unread[key] ?? 0;
    String sub = '';
    if (last != null) {
      final mine = last.from.toLowerCase() == app.meKey;
      sub = (mine ? 'Вы: ' : (key == 'general' ? '${last.fromDisplay}: ' : '')) + last.preview;
    }
    return ListTile(
      leading: avatar,
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (last != null) Text(fmtTime(last.ts), style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          if (n > 0)
            Container(
              margin: const EdgeInsets.only(top: 4),
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(12)),
              child: Text('$n', style: TextStyle(color: cs.onPrimary, fontSize: 12, fontWeight: FontWeight.w600)),
            ),
        ],
      ),
      onTap: () => _open(context, key),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final list = app.sortedChats;
        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Friends Chat'),
                if (!app.connected) const Text('подключение…', style: TextStyle(fontSize: 12, fontWeight: FontWeight.normal)),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen())),
                  child: Avatar(name: app.me ?? '?', v: app.profile?.avatarV ?? 0, size: 36),
                ),
              ),
            ],
          ),
          body: ListView(
            children: [
              _tile(context, 'general', 'Общий чат', const Avatar(name: 'general', group: true)),
              for (final p in list)
                _tile(context, p.name.toLowerCase(), p.displayName,
                    Avatar(name: p.name, v: p.avatarV, online: app.online.contains(p.name.toLowerCase()))),
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text('Нажми кнопку внизу и найди друга по @юзернейму',
                      textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                ),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SearchScreen())),
            child: const Icon(Icons.person_add_alt_1),
          ),
        );
      },
    );
  }
}
