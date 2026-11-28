import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../api.dart';
import '../state.dart';
import '../widgets.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final TextEditingController _dn, _un, _about, _phone;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final p = app.profile;
    _dn = TextEditingController(text: p?.displayName ?? app.me ?? '');
    _un = TextEditingController(text: p?.username ?? '');
    _about = TextEditingController(text: p?.about ?? '');
    _phone = TextEditingController(text: p?.phone ?? '');
  }

  void _snack(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await app.saveProfile(_dn.text.trim(), _un.text.trim().replaceFirst('@', ''), _about.text.trim(), _phone.text.trim());
      _snack('Сохранено');
    } on ApiException catch (e) {
      _snack(e.message);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _pickAvatar() async {
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 512, maxHeight: 512, imageQuality: 80);
      if (x == null) return;
      setState(() => _busy = true);
      await app.uploadAvatar(await x.readAsBytes());
    } on ApiException catch (e) {
      _snack(e.message);
    } catch (_) {
      _snack('Не удалось выбрать фото');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Выйти из аккаунта?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Выйти')),
        ],
      ),
    );
    if (ok == true) {
      if (mounted) Navigator.popUntil(context, (r) => r.isFirst);
      await app.logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('Профиль')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: GestureDetector(
                onTap: _busy ? null : _pickAvatar,
                child: Stack(
                  children: [
                    Avatar(name: app.me ?? '?', v: app.profile?.avatarV ?? 0, size: 96),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: CircleAvatar(radius: 16, backgroundColor: Theme.of(context).colorScheme.primary, child: const Icon(Icons.camera_alt, size: 16, color: Colors.white)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Center(child: Text('Логин: ${app.me ?? ''}', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))),
            const SizedBox(height: 20),
            TextField(controller: _dn, maxLength: 32, decoration: const InputDecoration(labelText: 'Имя', border: OutlineInputBorder())),
            const SizedBox(height: 8),
            TextField(controller: _un, autocorrect: false, decoration: const InputDecoration(labelText: 'Юзернейм (для поиска)', prefixText: '@', border: OutlineInputBorder())),
            const SizedBox(height: 16),
            TextField(controller: _about, maxLength: 300, maxLines: 3, decoration: const InputDecoration(labelText: 'О себе', border: OutlineInputBorder())),
            const SizedBox(height: 8),
            TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Телефон (+7XXXXXXXXXX)', border: OutlineInputBorder())),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _busy ? null : _save,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              child: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Сохранить'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _logout,
              icon: const Icon(Icons.logout),
              label: const Text('Выйти'),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
            ),
            const SizedBox(height: 16),
            Center(child: Text('Сервер: ${app.api.base}', style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant))),
          ],
        ),
      ),
    );
  }
}
