import 'package:flutter/material.dart';
import 'state.dart';

class Avatar extends StatelessWidget {
  final String name;
  final int v;
  final double size;
  final bool online;
  final bool group;
  const Avatar({super.key, required this.name, this.v = 0, this.size = 44, this.online = false, this.group = false});

  Color _color() {
    final h = name.codeUnits.fold<int>(0, (a, c) => (a * 31 + c) & 0xFFFFFF);
    return HSLColor.fromAHSL(1, (h % 360).toDouble(), .5, .45).toColor();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final initial = name.isEmpty ? '?' : String.fromCharCode(name.runes.first).toUpperCase();
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          CircleAvatar(
            radius: size / 2,
            backgroundColor: group ? cs.primary : _color(),
            foregroundImage: (!group && v > 0) ? NetworkImage(app.api.avatarUrl(name, v)) : null,
            child: group
                ? Icon(Icons.groups, color: Colors.white, size: size * .55)
                : Text(initial, style: TextStyle(color: Colors.white, fontSize: size * .42, fontWeight: FontWeight.w600)),
          ),
          if (online)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: size * .27,
                height: size * .27,
                decoration: BoxDecoration(
                  color: const Color(0xFF2ECC71),
                  shape: BoxShape.circle,
                  border: Border.all(color: cs.surface, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
