import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'state.dart';
import 'theme.dart';

/// Аватарка: фото или буква на градиенте. Как на сайте: скруглённый квадрат (32%), в профиле и звонках — круг.
class Avatar extends StatelessWidget {
  final String name; // ник (нужен для ссылки на фото и цвета)
  final String? label; // имя для первой буквы
  final int v;
  final double size;
  final bool online;
  final bool group;
  final bool round;
  const Avatar({
    super.key,
    required this.name,
    this.label,
    this.v = 0,
    this.size = 54,
    this.online = false,
    this.group = false,
    this.round = false,
  });

  Widget _letter(Pal pal) {
    final src = (label != null && label!.isNotEmpty) ? label! : name;
    final initial = src.isEmpty ? '?' : String.fromCharCode(src.runes.first).toUpperCase();
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: avatarGradient(name)),
      ),
      child: Text(initial, style: TextStyle(color: Colors.white, fontSize: size * .41, fontWeight: FontWeight.w600)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = app.pal;
    Widget inner;
    if (group) {
      inner = Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [pal.accent.withAlpha(200), pal.accent]),
        ),
        child: Icon(Icons.chat_bubble, color: Colors.white, size: size * .5),
      );
    } else if (v > 0) {
      inner = Image.network(
        app.api.avatarUrl(name, v),
        fit: BoxFit.cover,
        width: size,
        height: size,
        errorBuilder: (_, __, ___) => _letter(pal),
      );
    } else {
      inner = _letter(pal);
    }
    final radius = BorderRadius.circular(round ? size / 2 : size * .32);
    final avatar = SizedBox(width: size, height: size, child: ClipRRect(borderRadius: radius, child: inner));
    if (!online) return avatar;
    final dot = size * .26;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          avatar,
          Positioned(
            right: 0,
            bottom: 1,
            child: Container(
              width: dot,
              height: dot,
              decoration: BoxDecoration(
                color: const Color(0xFF4DCD5E),
                shape: BoxShape.circle,
                border: Border.all(color: pal.sidebarBg, width: 2.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Круглая кнопка-иконка 40x40 (.icon-btn).
class IconBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final Color? color;
  final double size;
  const IconBtn({super.key, required this.icon, this.onTap, this.tooltip, this.color, this.size = 22});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip ?? '',
      child: InkResponse(
        onTap: onTap,
        radius: 24,
        child: SizedBox(width: 40, height: 40, child: Icon(icon, size: size, color: color)),
      ),
    );
  }
}

/// Шапка как на сайте: 56px, цвет темы, лёгкая тень.
class AppHeader extends StatelessWidget implements PreferredSizeWidget {
  final Widget? leading;
  final Widget title;
  final List<Widget> actions;
  final double leftPad;
  const AppHeader({super.key, this.leading, required this.title, this.actions = const [], this.leftPad = 20});

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    final pal = app.pal;
    final top = MediaQuery.of(context).padding.top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: pal.brightness == Brightness.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Container(
        height: 56 + top,
        padding: EdgeInsets.only(top: top, left: leading != null ? 4 : leftPad, right: 8),
        decoration: BoxDecoration(
          color: pal.headerBg,
          boxShadow: const [BoxShadow(color: Color(0x2E000000), offset: Offset(0, 1), blurRadius: 2)],
        ),
        child: DefaultTextStyle(
          style: TextStyle(color: pal.headerText, fontSize: 20, fontWeight: FontWeight.w600),
          child: IconTheme(
            data: IconThemeData(color: pal.headerText, size: 22),
            child: Row(
              children: [
                if (leading != null) leading!,
                Expanded(child: title),
                ...actions,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
