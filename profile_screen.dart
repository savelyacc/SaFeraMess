import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../api.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final TextEditingController _dn, _un, _about, _phone;
  bool _busy = false;
  String _saved = '';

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
    setState(() {
      _busy = true;
      _saved = '';
    });
    try {
      await app.saveProfile(_dn.text.trim(), _un.text.trim().replaceFirst('@', ''), _about.text.trim(), _phone.text.trim());
      _saved = 'Сохранено';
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

  Widget _label(String t, Pal pal, {double top = 0}) => Padding(
        padding: EdgeInsets.only(top: top, bottom: 10),
        child: Text(t, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: pal.accent)),
      );

  Widget _hint(String t, Pal pal) => Padding(
        padding: const EdgeInsets.only(top: 2, bottom: 12),
        child: Text(t, style: TextStyle(fontSize: 12, color: pal.textMuted)),
      );

  Widget _field(TextEditingController c, Pal pal, {String? hint, int maxLen = 0, int lines = 1, TextInputType? type, String? prefix}) {
    return TextField(
      controller: c,
      maxLength: maxLen > 0 ? maxLen : null,
      minLines: lines,
      maxLines: lines == 1 ? 1 : 6,
      keyboardType: type,
      autocorrect: false,
      style: TextStyle(fontSize: 16, color: pal.text),
      cursorColor: pal.accent,
      decoration: InputDecoration(
        hintText: hint,
        prefixText: prefix,
        hintStyle: TextStyle(color: pal.textMuted),
        counterText: '',
        isDense: false,
        filled: true,
        fillColor: pal.bg,
        contentPadding: const EdgeInsets.all(12),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: pal.border)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: pal.accent)),
      ),
    );
  }

  Widget _section(Pal pal, List<Widget> children) => Container(
        width: double.infinity,
        constraints: const BoxConstraints(maxWidth: 450),
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: pal.sidebarBg, borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
      );

  Widget _themeCard(Pal pal, Pal t) {
    final active = app.themeId == t.id;
    return GestureDetector(
      onTap: () => app.setTheme(t.id),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: pal.bg, borderRadius: BorderRadius.circular(12), border: Border.all(color: active ? pal.accent : Colors.transparent, width: 2)),
        child: Column(
          children: [
            Container(
              height: 60,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0x1A000000)),
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [t.chatBg, t.chatBg, t.msgMineBg, t.msgMineBg], stops: const [0, .5, .5, 1]),
              ),
            ),
            const SizedBox(height: 8),
            Text(t.name, style: TextStyle(fontSize: 13, color: pal.text)),
          ],
        ),
      ),
    );
  }

  Widget _grid(List<Widget> items, {double aspect = 1}) => GridView.count(
        crossAxisCount: 3,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: aspect,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: items,
      );

  Widget _wallCard(Pal pal, Wall w) {
    final active = app.wallId == w.id;
    return GestureDetector(
      onTap: () => app.setWall(w.id),
      child: Container(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: active ? pal.accent : Colors.transparent, width: 2)),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(11),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (w.id == 'none') ColoredBox(color: pal.bg) else WallBox(wall: w),
              Positioned(
                left: 8,
                bottom: 6,
                right: 8,
                child: Text(w.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: w.id == 'none' ? pal.text : Colors.white, shadows: w.id == 'none' ? null : const [Shadow(blurRadius: 3, color: Color(0x80000000))])),
              ),
              if (active)
                Positioned(
                  right: 6,
                  top: 6,
                  child: Container(width: 22, height: 22, decoration: BoxDecoration(color: pal.accent, shape: BoxShape.circle), child: const Icon(Icons.check, size: 14, color: Colors.white)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _patternCard(Pal pal, List<String> d) {
    final active = app.patternId == d[0];
    return GestureDetector(
      onTap: () => app.setPattern(d[0]),
      child: Container(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: active ? pal.accent : Colors.transparent, width: 2)),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: pal.chatBg),
              if (d[0] == 'none')
                const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0x26808080), Color(0x0D808080)])))
              else
                CustomPaint(painter: BgPainter(d[0], null, 40)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final pal = app.pal;
        final p = app.profile;
        final shown = (p?.displayName.isNotEmpty ?? false) ? p!.displayName : (app.me ?? '');
        return Scaffold(
          backgroundColor: pal.bg,
          appBar: AppHeader(
            leading: IconBtn(icon: Icons.arrow_back_ios_new, size: 20, onTap: () => Navigator.pop(context)),
            title: const Text('Профиль'),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 40),
            child: Column(
              children: [
                GestureDetector(
                  onTap: _busy ? null : _pickAvatar,
                  child: SizedBox(
                    width: 110,
                    height: 110,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Avatar(name: app.me ?? '?', label: shown, v: p?.avatarV ?? 0, size: 110, round: true),
                        Positioned(
                          right: 2,
                          bottom: 2,
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(color: pal.accent, shape: BoxShape.circle, border: Border.all(color: pal.bg, width: 3)),
                            child: const Icon(Icons.edit, size: 15, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(shown, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: pal.text)),
                if ((p?.username ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('@${p!.username}', style: TextStyle(fontSize: 15, color: pal.accent))),
                Padding(padding: const EdgeInsets.only(top: 6, bottom: 24), child: Text('Friends Chat 2.0', style: TextStyle(fontSize: 13, color: pal.textMuted))),
                _section(pal, [
                  _label('Имя профиля', pal),
                  _field(_dn, pal, hint: 'Как тебя видят другие', maxLen: 32),
                  _label('Юзернейм', pal, top: 16),
                  _field(_un, pal, hint: 'например ivan_2000', maxLen: 20),
                  _hint('По нему тебя найдут другие. Латиница, цифры и _ (от 3 до 20 символов). Пока юзернейма нет, тебя никто не найдёт.', pal),
                  _label('О себе', pal, top: 8),
                  _field(_about, pal, hint: 'Расскажи о себе', maxLen: 300, lines: 3),
                  _label('Номер телефона', pal, top: 8),
                  _field(_phone, pal, hint: '+7XXXXXXXXXX', maxLen: 12, type: TextInputType.phone),
                  _hint('Номер должен начинаться на +7 (всего 10 цифр после). Его увидят другие. Можно оставить пустым.', pal),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _busy ? null : _save,
                      style: FilledButton.styleFrom(backgroundColor: pal.accent, padding: const EdgeInsets.symmetric(vertical: 13), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                      child: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Сохранить', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                    ),
                  ),
                  if (_saved.isNotEmpty) Center(child: Padding(padding: const EdgeInsets.only(top: 10), child: Text(_saved, style: const TextStyle(color: Color(0xFF4CAF50), fontSize: 14)))),
                ]),
                _section(pal, [
                  _label('Оформление', pal),
                  _grid([for (final t in palettes) _themeCard(pal, t)], aspect: .95),
                  const SizedBox(height: 24),
                  _label('Обои чата', pal),
                  _grid([for (final w in walls) _wallCard(pal, w)], aspect: 1.05),
                  const SizedBox(height: 24),
                  _label('Узор фона', pal),
                  _grid([for (final d in patternDefs) _patternCard(pal, d)], aspect: 1.4),
                ]),
                _section(pal, [
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _logout,
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE53935), padding: const EdgeInsets.symmetric(vertical: 13), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                      child: const Text('Выйти из аккаунта', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ]),
              ],
            ),
          ),
        );
      },
    );
  }
}
