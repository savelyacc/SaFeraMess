import 'dart:math' as math;
import 'package:flutter/material.dart';

Color _c(int rgb) => Color(0xFF000000 | rgb);

/// Палитра — те же цвета, что в CSS-переменных сайта (:root, theme-dark, theme-gray).
class Pal {
  final String id, name;
  final Brightness brightness;
  final Color bg, sidebarBg, chatBg, msgBg, msgMineBg, text, textMuted, border, accent;
  final Color headerBg, headerText, headerSub, time, timeMine, tick, quoteOther, quoteMine;
  final Color? basePattern;
  Pal({
    required this.id,
    required this.name,
    required this.brightness,
    required this.bg,
    required this.sidebarBg,
    required this.chatBg,
    required this.msgBg,
    required this.msgMineBg,
    required this.text,
    required this.textMuted,
    required this.border,
    required this.accent,
    required this.headerBg,
    required this.headerText,
    required this.headerSub,
    required this.time,
    required this.timeMine,
    required this.tick,
    required this.quoteOther,
    required this.quoteMine,
    this.basePattern,
  });
}

final Pal palLight = Pal(
  id: 'light', name: 'Светлая', brightness: Brightness.light,
  bg: _c(0xF3F1F8), sidebarBg: _c(0xFFFFFF), chatBg: _c(0xE9E6F2), msgBg: _c(0xFFFFFF), msgMineBg: _c(0xE6E0FF),
  text: _c(0x1B1B1F), textMuted: _c(0x77757F), border: _c(0xEBE9F0), accent: _c(0x6C5CE7),
  headerBg: _c(0xFFFFFF), headerText: _c(0x1B1B1F), headerSub: _c(0x8A8794),
  time: _c(0xA29FAE), timeMine: _c(0x8A7BD6), tick: _c(0x6C5CE7),
  quoteOther: const Color(0x1A6C5CE7), quoteMine: const Color(0x246C5CE7),
  basePattern: const Color(0x0D000000),
);

final Pal palDark = Pal(
  id: 'dark', name: 'Тёмная', brightness: Brightness.dark,
  bg: _c(0x121118), sidebarBg: _c(0x1C1A24), chatBg: _c(0x121118), msgBg: _c(0x26232F), msgMineBg: _c(0x4A3FA3),
  text: _c(0xF3F2F7), textMuted: _c(0x8C8899), border: _c(0x15131B), accent: _c(0xA78BFA),
  headerBg: _c(0x1C1A24), headerText: _c(0xF3F2F7), headerSub: _c(0x8C8899),
  time: _c(0x8C8899), timeMine: _c(0xC4B5FD), tick: _c(0xC4B5FD),
  quoteOther: const Color(0x24A78BFA), quoteMine: const Color(0x14FFFFFF),
  basePattern: const Color(0x09FFFFFF),
);

final Pal palGray = Pal(
  id: 'gray', name: 'Серая', brightness: Brightness.light,
  bg: _c(0xD0D3D8), sidebarBg: _c(0xE6E8EB), chatBg: _c(0xC8CCD2), msgBg: _c(0xF1F2F4), msgMineBg: _c(0xC6DCC9),
  text: _c(0x222222), textMuted: _c(0x5A5F66), border: _c(0xC4C8CE), accent: _c(0x6C5CE7),
  headerBg: _c(0xE6E8EB), headerText: _c(0x222222), headerSub: _c(0x6A6F76),
  time: _c(0x80858C), timeMine: _c(0x5F8F66), tick: _c(0x4F8F58),
  quoteOther: const Color(0x1A6C5CE7), quoteMine: const Color(0x246C5CE7),
  basePattern: null,
);

final List<Pal> palettes = [palLight, palDark, palGray];

// ---------- цвета аватарок и имён (как на сайте) ----------
const List<List<int>> _avColors = [
  [0xF6A5C0, 0xE0518A], [0xFFD27A, 0xF59F3B], [0x9BE3C4, 0x2FB989], [0x9EC5FF, 0x4F7DF0],
  [0xC7B2FF, 0x7C5CFF], [0xFFB199, 0xEE6A4A], [0x8FE0E8, 0x2AA9BD],
];
const List<int> _nameColors = [0xD9467A, 0xD9822B, 0x7C5CFF, 0x2F9E6F, 0x2A8FB0, 0xC25BD0, 0x5B6CF0];

int colorIdx(String name) {
  var h = 0;
  for (final u in name.toLowerCase().codeUnits) {
    h = (h * 31 + u) & 0xFFFFFFFF;
  }
  return h % 7;
}

List<Color> avatarGradient(String name) {
  final c = _avColors[colorIdx(name)];
  return [_c(c[0]), _c(c[1])];
}

Color nameColor(String name) => _c(_nameColors[colorIdx(name)]);

// ---------- обои ----------
class RG {
  final double x, y;
  final Color c;
  const RG(this.x, this.y, this.c);
}

class Wall {
  final String id, name;
  final List<RG> radials;
  final Color a, b;
  const Wall(this.id, this.name, this.radials, this.a, this.b);
}

final List<Wall> walls = [
  const Wall('none', 'Без обоев', [], Color(0x00000000), Color(0x00000000)),
  Wall('sunset', 'Закат', [RG(.15, .10, _c(0xFFB88C)), RG(.90, .20, _c(0xFF7EB3)), RG(.70, .95, _c(0x7F6BFF))], _c(0xFFD6A5), _c(0xC3A6FF)),
  Wall('ocean', 'Океан', [RG(.10, .15, _c(0x5EE7DF)), RG(.90, .30, _c(0x4FACFE)), RG(.40, 1, _c(0x2B5CFF))], _c(0xA1F4E8), _c(0x5A8DFF)),
  Wall('mint', 'Мята', [RG(.20, .10, _c(0xD4FC79)), RG(.85, .40, _c(0x96E6A1)), RG(.30, 1, _c(0x43C6AC))], _c(0xEAFFD0), _c(0x7FE3C0)),
  Wall('lavender', 'Лаванда', [RG(.15, .10, _c(0xE0C3FC)), RG(.90, .25, _c(0x8EC5FC)), RG(.50, 1, _c(0xF6A5E8))], _c(0xEFE3FF), _c(0xBCD4FF)),
  Wall('dawn', 'Рассвет', [RG(.80, .10, _c(0xFFF3A8)), RG(.10, .40, _c(0xFFB199)), RG(.70, 1, _c(0xFF6F91))], _c(0xFFE9B8), _c(0xFF9AA2)),
  Wall('cherry', 'Вишня', [RG(.15, .10, _c(0xFF9A9E)), RG(.90, .50, _c(0xD4547A)), RG(.30, 1, _c(0x7B2D5B))], _c(0xFFC1CC), _c(0xB2406C)),
  Wall('night', 'Ночь', [RG(.20, .10, _c(0x4B3FA3)), RG(.90, .40, _c(0x1F4E8C)), RG(.40, 1, _c(0x5A2A82))], _c(0x15122B), _c(0x0B1030)),
  Wall('aurora', 'Сияние', [RG(.15, .15, _c(0x1DE9B6)), RG(.85, .35, _c(0x7C4DFF)), RG(.40, 1, _c(0x00B0FF))], _c(0x0B1B2B), _c(0x101A3A)),
  Wall('forest', 'Лес', [RG(.15, .10, _c(0x3A7D5A)), RG(.90, .45, _c(0x1E5F4D)), RG(.40, 1, _c(0x0E3B36))], _c(0x123524), _c(0x0A2420)),
  Wall('graphite', 'Графит', [RG(.20, .10, _c(0x4A4F5C)), RG(.85, .50, _c(0x2F3440))], _c(0x23262E), _c(0x14161B)),
];

Wall wallById(String id) => walls.firstWhere((w) => w.id == id, orElse: () => walls.first);

class WallBox extends StatelessWidget {
  final Wall wall;
  const WallBox({super.key, required this.wall});

  @override
  Widget build(BuildContext context) {
    if (wall.id == 'none') return const SizedBox.shrink();
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: const Alignment(-.34, -1), end: const Alignment(.34, 1), colors: [wall.a, wall.b]),
          ),
        ),
        for (final r in wall.radials.reversed)
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(r.x * 2 - 1, r.y * 2 - 1),
                radius: 1.05,
                colors: [r.c, r.c.withAlpha(0)],
              ),
            ),
          ),
      ],
    );
  }
}

// ---------- узоры ----------
const List<List<String>> patternDefs = [
  ['none', 'Нет'], ['dots', 'Точки'], ['grid', 'Сетка'], ['diagonal', 'Диагональ'], ['waves', 'Волны'], ['cross', 'Кресты'],
];

class BgPainter extends CustomPainter {
  final String id;
  final Color? base;
  final double tile;
  const BgPainter(this.id, this.base, this.tile);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    switch (id) {
      case 'none': {
        if (base == null) return;
        final p = Paint()..color = base!;
        const rects = [
          [10, 10], [40, 20], [70, 10], [20, 50], [50, 60], [80, 50], [10, 80], [40, 90], [70, 80],
        ];
        for (var x = 0.0; x < w; x += 100) {
          for (var y = 0.0; y < h; y += 100) {
            for (final r in rects) {
              canvas.drawRect(Rect.fromLTWH(x + r[0], y + r[1], 10, 10), p);
            }
          }
        }
        break;
      }
      case 'dots': {
        final p = Paint()..color = const Color.fromRGBO(128, 128, 128, .18);
        for (var x = 0.0; x < w; x += tile) {
          for (var y = 0.0; y < h; y += tile) {
            canvas.drawCircle(Offset(x + tile / 2, y + tile / 2), 1.2, p);
          }
        }
        break;
      }
      case 'grid': {
        final p = Paint()
          ..color = const Color.fromRGBO(128, 128, 128, .12)
          ..strokeWidth = 1;
        for (var x = 0.0; x < w; x += tile) {
          canvas.drawLine(Offset(x, 0), Offset(x, h), p);
        }
        for (var y = 0.0; y < h; y += tile) {
          canvas.drawLine(Offset(0, y), Offset(w, y), p);
        }
        break;
      }
      case 'diagonal': {
        final p = Paint()
          ..color = const Color.fromRGBO(128, 128, 128, .10)
          ..strokeWidth = 2;
        final step = 14 * math.sqrt2;
        for (var d = -h; d < w; d += step) {
          canvas.drawLine(Offset(d, 0), Offset(d + h, h), p);
        }
        break;
      }
      case 'waves': {
        final p = Paint()..color = const Color.fromRGBO(128, 128, 128, .12);
        final r = tile * 0.6708;
        for (var x = 0.0; x < w; x += tile) {
          for (var y = 0.0; y < h; y += tile) {
            final rect = Path()..addRect(Rect.fromLTWH(x, y, tile, tile));
            final circle = Path()..addOval(Rect.fromCircle(center: Offset(x + tile / 2, y + tile), radius: r));
            canvas.drawPath(Path.combine(PathOperation.difference, rect, circle), p);
          }
        }
        break;
      }
      case 'cross': {
        final p = Paint()
          ..color = const Color.fromRGBO(128, 128, 128, .14)
          ..strokeWidth = tile * 0.1414;
        for (var x = 0.0; x < w; x += tile) {
          for (var y = 0.0; y < h; y += tile) {
            canvas.save();
            canvas.clipRect(Rect.fromLTWH(x, y, tile, tile));
            canvas.drawLine(Offset(x, y), Offset(x + tile, y + tile), p);
            canvas.drawLine(Offset(x + tile, y), Offset(x, y + tile), p);
            canvas.restore();
          }
        }
        break;
      }
    }
  }

  @override
  bool shouldRepaint(BgPainter old) => old.id != id || old.base != base || old.tile != tile;
}

/// Фон чата: цвет темы + обои + узор (как #main на сайте).
class ChatBg extends StatelessWidget {
  final Pal pal;
  final String wallId, patternId;
  final Widget child;
  const ChatBg({super.key, required this.pal, required this.wallId, required this.patternId, required this.child});

  @override
  Widget build(BuildContext context) {
    final wall = wallById(wallId);
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: pal.chatBg),
        if (wall.id != 'none') WallBox(wall: wall),
        if (patternId != 'none' || wall.id == 'none')
          Positioned.fill(child: CustomPaint(painter: BgPainter(patternId, pal.basePattern, 120))),
        child,
      ],
    );
  }
}

ThemeData buildTheme(Pal p) {
  final base = ColorScheme.fromSeed(seedColor: p.accent, brightness: p.brightness);
  final cs = base.copyWith(
    primary: p.accent,
    onPrimary: Colors.white,
    surface: p.sidebarBg,
    onSurface: p.text,
    onSurfaceVariant: p.textMuted,
    surfaceContainerHighest: p.quoteOther,
    outline: p.border,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: cs,
    scaffoldBackgroundColor: p.bg,
    dividerColor: p.border,
    dialogTheme: DialogThemeData(backgroundColor: p.sidebarBg),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: p.sidebarBg),
    snackBarTheme: SnackBarThemeData(backgroundColor: p.text, contentTextStyle: TextStyle(color: p.sidebarBg)),
  );
}
