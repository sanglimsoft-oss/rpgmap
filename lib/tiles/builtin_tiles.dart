import 'dart:math' as math;
import 'dart:ui';

import 'package:rpgmap_core/rpgmap_core.dart';

// Every built-in tile is drawn by the code below, in a 64 x 64 square.
// No third-party artwork is bundled.

const tileUnit = 64.0;

enum TileSet { dungeon, village }

class BuiltinTile {
  const BuiltinTile(this.id, this.set, this.layer, this.en, this.ko, this.draw);

  final String id;
  final TileSet set;
  final MapLayer layer;
  final String en;
  final String ko;
  final void Function(Canvas canvas) draw;
}

const _full = Rect.fromLTWH(0, 0, tileUnit, tileUnit);
const _ink = Color(0xFF2B2A27);
const _wood = Color(0xFF8A6642);
const _woodDark = Color(0xFF5E432B);
const _stone = Color(0xFF8D8A83);
const _stoneDark = Color(0xFF55534F);
const _metal = Color(0xFF6E747A);
const _gold = Color(0xFFC9A44C);
const _water = Color(0xFF4E7F9E);
const _leaf = Color(0xFF55764A);

Color _shade(Color c, double amount) => Color.lerp(
  c,
  amount < 0 ? const Color(0xFF000000) : const Color(0xFFFFFFFF),
  amount.abs(),
)!;

Paint _fill(Color color) => Paint()..color = color;

Paint _line(Color color, [double width = 2]) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round;

void _box(Canvas c, Rect r, Color color, {double radius = 2}) {
  final shape = RRect.fromRectAndRadius(r, Radius.circular(radius));
  c.drawRRect(shape, _fill(color));
  c.drawRRect(shape, _line(_ink, 1.5));
}

void _disc(Canvas c, double x, double y, double r, Color color) {
  c.drawCircle(Offset(x, y), r, _fill(color));
  c.drawCircle(Offset(x, y), r, _line(_ink, 1.5));
}

void _poly(Canvas c, List<double> xy, Color color) {
  final path = Path()..moveTo(xy[0], xy[1]);
  for (var i = 2; i < xy.length; i += 2) {
    path.lineTo(xy[i], xy[i + 1]);
  }
  path.close();
  c.drawPath(path, _fill(color));
  c.drawPath(path, _line(_ink, 1.5));
}

void _speckle(Canvas c, Color base, int seed, {int count = 70}) {
  c.drawRect(_full, _fill(base));
  final random = math.Random(seed);
  for (var i = 0; i < count; i++) {
    c.drawCircle(
      Offset(2 + random.nextDouble() * 60, 2 + random.nextDouble() * 60),
      0.8 + random.nextDouble() * 1.4,
      _fill(_shade(base, random.nextBool() ? 0.12 : -0.14)),
    );
  }
}

/// Courses of blocks; edges wrap so neighbouring tiles join up.
void _courses(
  Canvas c,
  Color base,
  int seed, {
  required double width,
  required double height,
  bool stagger = true,
}) {
  c.drawRect(_full, _fill(_shade(base, -0.35)));
  final random = math.Random(seed);
  c.save();
  c.clipRect(_full);
  var row = 0;
  for (var y = 0.0; y < tileUnit; y += height, row++) {
    final shift = stagger && row.isOdd ? -width / 2 : 0.0;
    final shades = [
      for (var i = 0; i < 9; i++) (random.nextDouble() - 0.5) * 0.18,
    ];
    final count = (tileUnit / width).round();
    var i = 0;
    for (var x = shift; x < tileUnit; x += width, i++) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x + 1, y + 1, width - 2, height - 2),
          const Radius.circular(2),
        ),
        _fill(_shade(base, shades[i % count])),
      );
    }
  }
  c.restore();
}

void _waves(Canvas c, Color base) {
  c.drawRect(_full, _fill(base));
  for (var y = 10.0; y < tileUnit; y += 18) {
    final path = Path()..moveTo(0, y);
    for (var x = 0.0; x < tileUnit; x += 32) {
      path.quadraticBezierTo(x + 8, y - 6, x + 16, y);
      path.quadraticBezierTo(x + 24, y + 6, x + 32, y);
    }
    c.drawPath(path, _line(_shade(base, 0.25), 1.5));
  }
}

/// Connection bits for wall, fence, road and river pieces.
const _n = 1, _e = 2, _s = 4, _w = 8;

const _shapes = [
  ('straight', 'straight', '직선', _e | _w),
  ('corner', 'corner', '모서리', _e | _s),
  ('tee', 'T junction', 'T자', _e | _s | _w),
  ('cross', 'crossing', '십자', _n | _e | _s | _w),
  ('end', 'end', '끝', _w),
];

Path _piece(int links, double half) {
  var path = Path()
    ..addRect(Rect.fromLTRB(32 - half, 32 - half, 32 + half, 32 + half));
  for (final (bit, rect) in [
    (_n, Rect.fromLTRB(32 - half, 0, 32 + half, 32)),
    (_e, Rect.fromLTRB(32, 32 - half, 64, 32 + half)),
    (_s, Rect.fromLTRB(32 - half, 32, 32 + half, 64)),
    (_w, Rect.fromLTRB(0, 32 - half, 32, 32 + half)),
  ]) {
    if (links & bit != 0) {
      path = Path.combine(PathOperation.union, path, Path()..addRect(rect));
    }
  }
  return path;
}

List<BuiltinTile> _family(
  String id,
  TileSet set,
  MapLayer layer,
  String en,
  String ko,
  double half,
  void Function(Canvas) texture, {
  Color? edge,
}) => [
  for (final (key, shapeEn, shapeKo, links) in _shapes)
    BuiltinTile('$id.$key', set, layer, '$en $shapeEn', '$ko $shapeKo', (c) {
      final path = _piece(links, half);
      c.save();
      c.clipPath(path);
      texture(c);
      if (edge != null) c.drawPath(path, _line(edge, 4));
      c.restore();
    }),
];

void _stairs(Canvas c, bool down) {
  _box(c, const Rect.fromLTWH(8, 4, 48, 56), _stone);
  for (var i = 0; i < 7; i++) {
    final t = down ? i / 7 : 1 - i / 7;
    c.drawRect(
      Rect.fromLTWH(10, 6 + i * 7.6, 44, 6),
      _fill(_shade(_stone, 0.3 - t * 0.7)),
    );
  }
  final tip = down ? 46.0 : 18.0, base = down ? 34.0 : 30.0;
  _poly(c, [32, tip, 22, base, 42, base], _gold);
}

void _door(Canvas c, Color color, {bool open = false}) {
  c.drawRect(const Rect.fromLTWH(0, 24, 10, 16), _fill(_stoneDark));
  c.drawRect(const Rect.fromLTWH(54, 24, 10, 16), _fill(_stoneDark));
  if (open) {
    _box(c, const Rect.fromLTWH(10, 32, 9, 30), color);
    c.drawArc(
      const Rect.fromLTWH(-20, -10, 78, 84),
      0,
      math.pi / 2,
      false,
      _line(_ink, 1),
    );
  } else {
    _box(c, const Rect.fromLTWH(10, 26, 44, 12), color);
    c.drawLine(const Offset(32, 26), const Offset(32, 38), _line(_ink, 1.5));
    _disc(c, 27, 32, 2, _gold);
    _disc(c, 37, 32, 2, _gold);
  }
}

void _chest(Canvas c, bool open) {
  _box(c, const Rect.fromLTWH(12, 26, 40, 24), _wood, radius: 4);
  if (open) {
    _box(c, const Rect.fromLTWH(12, 12, 40, 12), _woodDark);
    c.drawRect(const Rect.fromLTWH(16, 28, 32, 10), _fill(_ink));
    for (var i = 0; i < 4; i++) {
      _disc(c, 21.0 + i * 7.4, 34, 4, _gold);
    }
  } else {
    c.drawLine(const Offset(12, 36), const Offset(52, 36), _line(_ink, 2));
    _box(c, const Rect.fromLTWH(28, 32, 8, 10), _gold);
  }
}

void _tree(Canvas c, Color color) {
  for (final (x, y, r) in const [
    (22.0, 26.0, 15.0),
    (42.0, 26.0, 15.0),
    (24.0, 43.0, 14.0),
    (42.0, 42.0, 15.0),
  ]) {
    _disc(c, x, y, r, color);
  }
  c.drawCircle(const Offset(32, 33), 16, _fill(_shade(color, 0.08)));
}

void _roof(Canvas c, Color color, int kind) {
  _courses(c, color, 40 + kind, width: 12, height: 10);
  if (kind == 1) {
    c.drawRect(const Rect.fromLTWH(0, 28, 64, 8), _fill(_shade(color, -0.45)));
  } else if (kind == 2) {
    c.drawRect(const Rect.fromLTWH(56, 0, 8, 64), _fill(_woodDark));
  }
}

void _rug(Canvas c, Color color) {
  _box(c, const Rect.fromLTWH(8, 4, 48, 56), color);
  c.drawRect(const Rect.fromLTWH(14, 10, 36, 44), _line(_gold, 2));
  _poly(c, [32, 18, 44, 32, 32, 46, 20, 32], _shade(color, -0.2));
}

void _stall(Canvas c, Color color) {
  _box(c, const Rect.fromLTWH(6, 8, 52, 48), const Color(0xFFE3DCCB));
  for (var i = 0; i < 4; i++) {
    c.drawRect(Rect.fromLTWH(8 + i * 13.0, 9, 7, 46), _fill(color));
  }
  c.drawLine(const Offset(6, 32), const Offset(58, 32), _line(_ink, 2));
}

void _marker(Canvas c, Color color, void Function() symbol) {
  _disc(c, 32, 32, 20, color);
  symbol();
}

List<BuiltinTile> _build() {
  const d = TileSet.dungeon, v = TileSet.village;
  const f = MapLayer.floor, s = MapLayer.structure, p = MapLayer.prop;
  const white = Color(0xFFF2EFE6);
  BuiltinTile t(
    String id,
    TileSet set,
    MapLayer layer,
    String en,
    String ko,
    void Function(Canvas) draw,
  ) => BuiltinTile(id, set, layer, en, ko, draw);

  return [
    // Dungeon floors.
    for (final (i, (key, en, ko, color)) in const [
      ('gray', 'Gray flagstone', '회색 판석', Color(0xFF9B988F)),
      ('dark', 'Dark flagstone', '어두운 판석', Color(0xFF6C6A66)),
      ('warm', 'Sandstone flags', '사암 판석', Color(0xFFA9957A)),
      ('moss', 'Mossy flagstone', '이끼 판석', Color(0xFF7E8871)),
      ('blue', 'Slate flags', '청석 판석', Color(0xFF7C8793)),
      ('red', 'Red flagstone', '붉은 판석', Color(0xFF93716A)),
    ].indexed)
      t('d.floor.$key', d, f, en, ko, (c) {
        _courses(c, color, 3 + i, width: 32, height: 32);
      }),
    t('d.floor.cobble', d, f, 'Cobbles', '자갈 바닥', (c) {
      _courses(c, _stone, 11, width: 16, height: 16);
    }),
    t('d.floor.small', d, f, 'Small tiles', '작은 타일', (c) {
      _courses(
        c,
        const Color(0xFFA39C8C),
        12,
        width: 16,
        height: 16,
        stagger: false,
      );
    }),
    t('d.floor.plank', d, f, 'Planks', '널마루', (c) {
      _courses(c, _wood, 13, width: 64, height: 16);
    }),
    t('d.floor.darkplank', d, f, 'Dark planks', '짙은 널마루', (c) {
      _courses(c, _woodDark, 14, width: 64, height: 12.8);
    }),
    t('d.floor.marble', d, f, 'Checkered marble', '체크 대리석', (c) {
      c.drawRect(_full, _fill(white));
      for (final (x, y) in const [(0.0, 0.0), (32.0, 32.0)]) {
        c.drawRect(Rect.fromLTWH(x, y, 32, 32), _fill(_stoneDark));
      }
    }),
    t('d.floor.dirt', d, f, 'Dirt', '흙바닥', (c) {
      _speckle(c, const Color(0xFF85705A), 1);
    }),
    t('d.floor.cave', d, f, 'Cave ground', '동굴 바닥', (c) {
      _speckle(c, const Color(0xFF5F574F), 2, count: 110);
    }),
    t('d.floor.sand', d, f, 'Sand', '모래', (c) {
      _speckle(c, const Color(0xFFCDB98F), 3);
    }),
    t('d.floor.water', d, f, 'Water', '물', (c) => _waves(c, _water)),
    t('d.floor.deep', d, f, 'Deep water', '깊은 물', (c) {
      _waves(c, const Color(0xFF2F5670));
    }),
    t('d.floor.lava', d, f, 'Lava', '용암', (c) {
      _waves(c, const Color(0xFFB0522B));
    }),
    t('d.floor.ice', d, f, 'Ice', '얼음', (c) {
      c.drawRect(_full, _fill(const Color(0xFFB9D3DD)));
      c.drawLine(const Offset(8, 40), const Offset(30, 18), _line(white, 2));
      c.drawLine(const Offset(34, 54), const Offset(54, 34), _line(white, 2));
    }),
    t('d.floor.pit', d, f, 'Pit', '구덩이', (c) {
      c.drawRect(_full, _fill(_stoneDark));
      c.drawRect(const Rect.fromLTWH(6, 6, 52, 52), _fill(_ink));
      c.drawRect(
        const Rect.fromLTWH(14, 14, 36, 36),
        _fill(const Color(0xFF121210)),
      );
    }),

    // Dungeon walls and structures.
    for (final (id, en, ko, color, width, height) in const [
      ('stone', 'Stone wall', '돌벽', _stoneDark, 21.3, 16.0),
      ('brick', 'Brick wall', '벽돌벽', Color(0xFF8C5444), 16.0, 8.0),
      ('cave', 'Rock wall', '암벽', Color(0xFF4A423B), 12.8, 12.8),
    ]) ...[
      t('d.wall.$id', d, s, '$en block', '$ko 채움', (c) {
        _courses(c, color, 20, width: width, height: height);
      }),
      ..._family('d.wall.$id', d, s, en, ko, 10, (c) {
        _courses(c, color, 21, width: width, height: height);
      }, edge: _ink),
    ],
    t('d.door.wood', d, s, 'Wooden door', '나무 문', (c) => _door(c, _wood)),
    t('d.door.iron', d, s, 'Iron door', '철문', (c) => _door(c, _metal)),
    t('d.door.open', d, s, 'Open door', '열린 문', (c) {
      _door(c, _wood, open: true);
    }),
    t('d.door.secret', d, s, 'Secret door', '비밀문', (c) {
      c.drawRect(const Rect.fromLTWH(0, 22, 64, 20), _fill(_stoneDark));
      _marker(c, white, () {
        c.drawArc(
          const Rect.fromLTWH(24, 22, 16, 11),
          math.pi,
          math.pi * 1.6,
          false,
          _line(_ink, 3),
        );
        c.drawArc(
          const Rect.fromLTWH(24, 31, 16, 11),
          math.pi * 1.6,
          math.pi * 1.6,
          false,
          _line(_ink, 3),
        );
      });
    }),
    t('d.gate', d, s, 'Portcullis', '내리닫이 창살문', (c) {
      for (var x = 8.0; x < 64; x += 12) {
        _disc(c, x, 32, 4, _metal);
      }
      c.drawLine(const Offset(0, 32), const Offset(64, 32), _line(_ink, 1.5));
    }),
    t('d.bars', d, s, 'Iron bars', '쇠창살', (c) {
      c.drawRect(const Rect.fromLTWH(0, 27, 64, 4), _fill(_metal));
      c.drawRect(const Rect.fromLTWH(0, 35, 64, 4), _fill(_metal));
      for (var x = 6.0; x < 64; x += 13) {
        _box(c, Rect.fromLTWH(x, 22, 4, 22), _metal);
      }
    }),
    t('d.stairs.down', d, s, 'Stairs down', '내려가는 계단', (c) {
      _stairs(c, true);
    }),
    t('d.stairs.up', d, s, 'Stairs up', '올라가는 계단', (c) {
      _stairs(c, false);
    }),
    t('d.pillar.round', d, s, 'Round pillar', '둥근 기둥', (c) {
      _disc(c, 32, 32, 20, _stone);
      _disc(c, 32, 32, 13, _shade(_stone, 0.25));
    }),
    t('d.pillar.square', d, s, 'Square pillar', '사각 기둥', (c) {
      _box(c, const Rect.fromLTWH(14, 14, 36, 36), _stone);
      _box(c, const Rect.fromLTWH(21, 21, 22, 22), _shade(_stone, 0.25));
    }),
    t('d.bridge', d, s, 'Wooden bridge', '나무다리', (c) {
      for (var x = 2.0; x < 64; x += 10) {
        _box(c, Rect.fromLTWH(x, 12, 8, 40), _wood);
      }
      c.drawLine(const Offset(0, 14), const Offset(64, 14), _line(_ink, 3));
      c.drawLine(const Offset(0, 50), const Offset(64, 50), _line(_ink, 3));
    }),
    t('d.rubble', d, s, 'Rubble', '돌무더기', (c) {
      _poly(c, [6, 48, 14, 30, 28, 34, 30, 52], _stone);
      _poly(c, [26, 30, 40, 12, 52, 26, 44, 40], _stoneDark);
      _poly(c, [34, 52, 42, 38, 58, 42, 54, 56], _stone);
      _disc(c, 16, 18, 6, _stoneDark);
    }),
    t('d.arch', d, s, 'Archway', '아치문', (c) {
      _box(c, const Rect.fromLTWH(0, 20, 14, 24), _stone);
      _box(c, const Rect.fromLTWH(50, 20, 14, 24), _stone);
      c.drawLine(const Offset(14, 32), const Offset(50, 32), _line(_ink, 1));
    }),

    // Dungeon props.
    t('d.chest', d, p, 'Chest', '상자', (c) => _chest(c, false)),
    t('d.chest.open', d, p, 'Open chest', '열린 상자', (c) => _chest(c, true)),
    t('d.table.round', d, p, 'Round table', '원탁', (c) {
      _disc(c, 32, 32, 22, _wood);
      _disc(c, 32, 32, 16, _shade(_wood, 0.15));
    }),
    t('d.table.long', d, p, 'Long table', '긴 탁자', (c) {
      _box(c, const Rect.fromLTWH(4, 18, 56, 28), _wood);
      c.drawLine(const Offset(8, 32), const Offset(56, 32), _line(_woodDark));
    }),
    t('d.chair', d, p, 'Chair', '의자', (c) {
      _box(c, const Rect.fromLTWH(20, 22, 24, 24), _wood);
      _box(c, const Rect.fromLTWH(20, 14, 24, 8), _woodDark);
    }),
    t('d.bed', d, p, 'Bed', '침대', (c) {
      _box(c, const Rect.fromLTWH(14, 4, 36, 56), _woodDark);
      _box(c, const Rect.fromLTWH(18, 8, 28, 48), white);
      _box(c, const Rect.fromLTWH(22, 11, 20, 10), white, radius: 4);
      _box(c, const Rect.fromLTWH(18, 26, 28, 30), const Color(0xFF7A4B4B));
    }),
    t('d.barrel', d, p, 'Barrel', '통', (c) {
      _disc(c, 32, 32, 19, _wood);
      c.drawCircle(const Offset(32, 32), 14, _line(_metal, 3));
      c.drawLine(const Offset(32, 18), const Offset(32, 46), _line(_woodDark));
    }),
    t('d.crate', d, p, 'Crate', '나무 궤짝', (c) {
      _box(c, const Rect.fromLTWH(12, 12, 40, 40), _wood);
      c.drawRect(const Rect.fromLTWH(17, 17, 30, 30), _line(_woodDark, 3));
      c.drawLine(const Offset(18, 46), const Offset(46, 18), _line(_woodDark));
    }),
    t('d.torch', d, p, 'Torch', '횃불', (c) {
      c.drawCircle(const Offset(32, 24), 18, _fill(const Color(0x55E0913B)));
      _box(c, const Rect.fromLTWH(28, 28, 8, 26), _woodDark);
      _poly(c, [32, 8, 42, 26, 32, 32, 22, 26], const Color(0xFFD97B2E));
    }),
    t('d.campfire', d, p, 'Campfire', '모닥불', (c) {
      for (var i = 0; i < 8; i++) {
        final a = i * math.pi / 4;
        _disc(c, 32 + 21 * math.cos(a), 32 + 21 * math.sin(a), 5, _stone);
      }
      _poly(c, [32, 14, 44, 34, 32, 46, 20, 34], const Color(0xFFD97B2E));
      _poly(c, [32, 26, 38, 36, 32, 43, 26, 36], _gold);
    }),
    t('d.altar', d, p, 'Altar', '제단', (c) {
      _box(c, const Rect.fromLTWH(8, 18, 48, 28), _stone);
      _box(c, const Rect.fromLTWH(14, 22, 36, 20), white);
      _disc(c, 32, 32, 5, _gold);
    }),
    t('d.statue', d, p, 'Statue', '석상', (c) {
      _box(c, const Rect.fromLTWH(12, 12, 40, 40), _stoneDark);
      _disc(c, 32, 32, 14, _stone);
      _disc(c, 32, 27, 7, _shade(_stone, 0.3));
    }),
    t('d.shelf', d, p, 'Bookshelf', '책장', (c) {
      _box(c, const Rect.fromLTWH(4, 6, 56, 22), _woodDark);
      for (var i = 0; i < 9; i++) {
        c.drawRect(
          Rect.fromLTWH(7 + i * 5.7, 9, 4, 16),
          _fill(const [Color(0xFF7A4B4B), _gold, Color(0xFF4F6675)][i % 3]),
        );
      }
    }),
    t('d.bones', d, p, 'Bones', '뼈', (c) {
      for (final (a, b) in const [
        (Offset(14, 18), Offset(40, 36)),
        (Offset(18, 48), Offset(48, 22)),
      ]) {
        c.drawLine(a, b, _line(_ink, 7));
        c.drawLine(a, b, _line(white, 4));
      }
      _disc(c, 46, 46, 7, white);
    }),
    t('d.skull', d, p, 'Skull', '해골', (c) {
      _disc(c, 32, 28, 16, white);
      _box(c, const Rect.fromLTWH(24, 38, 16, 12), white);
      c.drawCircle(const Offset(26, 29), 4, _fill(_ink));
      c.drawCircle(const Offset(38, 29), 4, _fill(_ink));
    }),
    t('d.trap', d, p, 'Spike trap', '가시 함정', (c) {
      _box(c, const Rect.fromLTWH(8, 8, 48, 48), _stoneDark);
      for (var y = 14.0; y < 50; y += 14) {
        for (var x = 14.0; x < 50; x += 14) {
          _poly(c, [x, y + 9, x + 4.5, y - 2, x + 9, y + 9], white);
        }
      }
    }),
    t('d.lever', d, p, 'Lever', '레버', (c) {
      _box(c, const Rect.fromLTWH(20, 40, 24, 14), _stone);
      c.drawLine(const Offset(32, 44), const Offset(46, 18), _line(_ink, 6));
      _disc(c, 46, 18, 6, const Color(0xFF9A4B42));
    }),
    t('d.coins', d, p, 'Coins', '금화 더미', (c) {
      for (final (x, y) in const [
        (22.0, 38.0),
        (36.0, 42.0),
        (30.0, 28.0),
        (44.0, 32.0),
        (20.0, 24.0),
      ]) {
        _disc(c, x, y, 8, _gold);
      }
    }),
    t('d.potion', d, p, 'Potion', '물약', (c) {
      _box(c, const Rect.fromLTWH(27, 10, 10, 16), white);
      _disc(c, 32, 40, 16, const Color(0xFF8E4E72));
      c.drawCircle(const Offset(26, 35), 4, _fill(white));
    }),
    t('d.key', d, p, 'Key', '열쇠', (c) {
      c.drawCircle(const Offset(22, 32), 10, _line(_ink, 9));
      c.drawCircle(const Offset(22, 32), 10, _line(_gold, 5));
      _box(c, const Rect.fromLTWH(32, 29, 24, 6), _gold);
      _box(c, const Rect.fromLTWH(48, 34, 6, 9), _gold);
    }),
    t('d.rug.red', d, p, 'Red rug', '붉은 깔개', (c) {
      _rug(c, const Color(0xFF8A4A44));
    }),
    t('d.rug.blue', d, p, 'Blue rug', '푸른 깔개', (c) {
      _rug(c, const Color(0xFF445D78));
    }),
    t('d.fountain', d, p, 'Fountain', '분수', (c) {
      _disc(c, 32, 32, 27, _stone);
      _disc(c, 32, 32, 20, _water);
      _disc(c, 32, 32, 7, _shade(_stone, 0.3));
    }),
    t('d.cauldron', d, p, 'Cauldron', '가마솥', (c) {
      _disc(c, 32, 32, 21, _ink);
      _disc(c, 32, 32, 15, _leaf);
      _disc(c, 27, 29, 4, _shade(_leaf, 0.35));
    }),
    t('d.anvil', d, p, 'Anvil', '모루', (c) {
      _poly(c, [
        6,
        22,
        50,
        22,
        58,
        28,
        44,
        34,
        38,
        34,
        38,
        42,
        48,
        50,
        16,
        50,
        26,
        42,
        26,
        34,
        14,
        32,
      ], _metal);
    }),
    t('d.web', d, p, 'Cobweb', '거미줄', (c) {
      for (var i = 0; i <= 4; i++) {
        final a = i * math.pi / 8;
        c.drawLine(
          Offset.zero,
          Offset(60 * math.cos(a), 60 * math.sin(a)),
          _line(white, 1.5),
        );
      }
      for (var r = 14.0; r <= 50; r += 12) {
        c.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: r),
          0,
          math.pi / 2,
          false,
          _line(white, 1.5),
        );
      }
    }),
    t('d.mushroom', d, p, 'Mushrooms', '버섯', (c) {
      for (final (x, y, r) in const [
        (24.0, 26.0, 12.0),
        (43.0, 35.0, 10.0),
        (25.0, 46.0, 7.0),
      ]) {
        _disc(c, x, y, r, const Color(0xFF9A6B57));
        c.drawCircle(Offset(x - r / 3, y - r / 3), r / 4, _fill(white));
      }
    }),
    t('d.mark.cross', d, p, 'X marker', 'X 표시', (c) {
      _marker(c, const Color(0xFF9A4B42), () {
        c.drawLine(const Offset(23, 23), const Offset(41, 41), _line(white, 6));
        c.drawLine(const Offset(41, 23), const Offset(23, 41), _line(white, 6));
      });
    }),
    t('d.mark.alert', d, p, 'Alert marker', '느낌표 표시', (c) {
      _marker(c, _gold, () {
        c.drawLine(const Offset(32, 20), const Offset(32, 34), _line(_ink, 6));
        c.drawCircle(const Offset(32, 44), 3.5, _fill(_ink));
      });
    }),
    t('d.mark.star', d, p, 'Star marker', '별 표시', (c) {
      _marker(c, const Color(0xFF445D78), () {
        _poly(c, [
          32,
          17,
          36,
          27,
          47,
          28,
          39,
          35,
          42,
          46,
          32,
          40,
          22,
          46,
          25,
          35,
          17,
          28,
          28,
          27,
        ], white);
      });
    }),

    // Village ground.
    for (final (i, (key, en, ko, color)) in const [
      ('light', 'Light grass', '연한 풀밭', Color(0xFF8CA36B)),
      ('plain', 'Grass', '풀밭', Color(0xFF758F59)),
      ('thick', 'Thick grass', '짙은 풀밭', Color(0xFF5D7749)),
      ('dry', 'Dry grass', '마른 풀밭', Color(0xFFA89F6C)),
      ('mud', 'Mud', '진흙', Color(0xFF6E5A45)),
      ('soil', 'Soil', '맨땅', Color(0xFF9A8061)),
      ('beach', 'Beach sand', '백사장', Color(0xFFD8C79E)),
      ('snow', 'Snow', '눈밭', Color(0xFFE6E9EA)),
      ('gravel', 'Gravel', '자갈밭', Color(0xFFA19C90)),
    ].indexed)
      t('v.ground.$key', v, f, en, ko, (c) => _speckle(c, color, 50 + i)),
    t('v.ground.flowers', v, f, 'Flower meadow', '꽃밭', (c) {
      _speckle(c, const Color(0xFF758F59), 61);
      final random = math.Random(62);
      for (var i = 0; i < 9; i++) {
        c.drawCircle(
          Offset(6 + random.nextDouble() * 52, 6 + random.nextDouble() * 52),
          3,
          _fill(const [white, _gold, Color(0xFFB7798C)][i % 3]),
        );
      }
    }),
    t('v.ground.field', v, f, 'Crop field', '밭', (c) {
      c.drawRect(_full, _fill(const Color(0xFF8B6F4E)));
      for (var y = 8.0; y < 64; y += 16) {
        for (var x = 6.0; x < 64; x += 13) {
          c.drawCircle(Offset(x, y), 4, _fill(_leaf));
        }
      }
    }),
    t('v.ground.wheat', v, f, 'Wheat field', '밀밭', (c) {
      c.drawRect(_full, _fill(const Color(0xFFB59A52)));
      for (var x = 4.0; x < 64; x += 8) {
        c.drawLine(
          Offset(x, 0),
          Offset(x, 64),
          _line(const Color(0xFFD3BC72), 3),
        );
      }
    }),
    t('v.ground.plaza', v, f, 'Paved square', '광장 포장', (c) {
      _courses(c, const Color(0xFFB3AB99), 63, width: 21.3, height: 16);
    }),
    t('v.ground.water', v, f, 'Pond water', '연못', (c) => _waves(c, _water)),
    ..._family('v.road.dirt', v, f, 'Dirt road', '흙길', 18, (c) {
      _speckle(c, const Color(0xFFB39873), 64);
    }),
    ..._family('v.road.stone', v, f, 'Stone road', '돌길', 18, (c) {
      _courses(c, _stone, 65, width: 16, height: 12.8);
    }),
    ..._family('v.river', v, f, 'River', '강', 20, (c) {
      _waves(c, _water);
    }, edge: _shade(_water, -0.3)),

    // Village buildings, fences and walls.
    for (final (id, en, ko, color) in const [
      ('red', 'Red roof', '붉은 지붕', Color(0xFF99584A)),
      ('blue', 'Blue roof', '푸른 지붕', Color(0xFF546B80)),
      ('brown', 'Brown roof', '갈색 지붕', Color(0xFF7D6047)),
      ('thatch', 'Thatched roof', '초가지붕', Color(0xFFB0965C)),
    ]) ...[
      t('v.roof.$id', v, s, en, ko, (c) => _roof(c, color, 0)),
      t('v.roof.$id.ridge', v, s, '$en ridge', '$ko 용마루', (c) {
        _roof(c, color, 1);
      }),
      t('v.roof.$id.edge', v, s, '$en edge', '$ko 끝단', (c) {
        _roof(c, color, 2);
      }),
    ],
    ..._family('v.fence', v, s, 'Fence', '울타리', 4, (c) {
      _courses(c, _wood, 66, width: 16, height: 64);
    }, edge: _ink),
    ..._family('v.hedge', v, s, 'Hedge', '생울타리', 10, (c) {
      _speckle(c, _leaf, 67, count: 140);
    }, edge: _shade(_leaf, -0.45)),
    ..._family('v.house', v, s, 'House wall', '집 벽', 6, (c) {
      c.drawRect(_full, _fill(const Color(0xFFD8CBB0)));
    }, edge: _woodDark),
    ..._family('v.rampart', v, s, 'Town wall', '성벽', 15, (c) {
      _courses(c, _stone, 68, width: 16, height: 16);
    }, edge: _ink),
    t('v.gate', v, s, 'Fence gate', '울타리 문', (c) {
      _box(c, const Rect.fromLTWH(0, 27, 8, 10), _woodDark);
      _box(c, const Rect.fromLTWH(56, 27, 8, 10), _woodDark);
      c.drawLine(const Offset(8, 32), const Offset(56, 32), _line(_wood, 4));
      c.drawLine(const Offset(8, 36), const Offset(56, 28), _line(_wood, 3));
    }),
    t('v.door', v, s, 'House door', '집 문', (c) => _door(c, _woodDark)),
    t('v.window', v, s, 'Window', '창문', (c) {
      _box(c, const Rect.fromLTWH(0, 26, 64, 12), const Color(0xFFD8CBB0));
      _box(c, const Rect.fromLTWH(18, 28, 28, 8), const Color(0xFF9CC0CF));
      c.drawLine(const Offset(32, 28), const Offset(32, 36), _line(_ink, 1.5));
    }),
    t('v.chimney', v, s, 'Chimney', '굴뚝', (c) {
      _box(c, const Rect.fromLTWH(18, 18, 28, 28), const Color(0xFF8C5444));
      _box(c, const Rect.fromLTWH(24, 24, 16, 16), _ink);
    }),
    t('v.bridge', v, s, 'Stone bridge', '돌다리', (c) {
      c.save();
      c.clipRect(const Rect.fromLTWH(0, 10, 64, 44));
      _courses(c, _stone, 69, width: 16, height: 11);
      c.restore();
      c.drawLine(const Offset(0, 10), const Offset(64, 10), _line(_ink, 4));
      c.drawLine(const Offset(0, 54), const Offset(64, 54), _line(_ink, 4));
    }),
    t('v.dock', v, s, 'Dock', '선착장', (c) {
      for (var y = 0.0; y < 64; y += 10.7) {
        _box(c, Rect.fromLTWH(10, y, 44, 9.5), _wood);
      }
    }),

    // Village props.
    t('v.tree.round', v, p, 'Tree', '나무', (c) => _tree(c, _leaf)),
    t('v.tree.autumn', v, p, 'Autumn tree', '단풍나무', (c) {
      _tree(c, const Color(0xFFAE7440));
    }),
    t('v.tree.blossom', v, p, 'Blossom tree', '꽃나무', (c) {
      _tree(c, const Color(0xFFC293A0));
    }),
    t('v.tree.pine', v, p, 'Pine', '소나무', (c) {
      _poly(c, [
        32,
        2,
        40,
        20,
        60,
        20,
        46,
        34,
        54,
        56,
        32,
        46,
        10,
        56,
        18,
        34,
        4,
        20,
        24,
        20,
      ], const Color(0xFF3F5E45));
      _disc(c, 32, 30, 5, _shade(_leaf, 0.2));
    }),
    t('v.tree.dead', v, p, 'Dead tree', '고목', (c) {
      for (var i = 0; i < 6; i++) {
        final a = i * math.pi / 3 + 0.3;
        c.drawLine(
          const Offset(32, 32),
          Offset(32 + 26 * math.cos(a), 32 + 26 * math.sin(a)),
          _line(_woodDark, 4),
        );
      }
      _disc(c, 32, 32, 8, _woodDark);
    }),
    t('v.bush', v, p, 'Bush', '덤불', (c) {
      _disc(c, 24, 36, 12, _leaf);
      _disc(c, 40, 36, 12, _leaf);
      _disc(c, 32, 26, 12, _shade(_leaf, 0.12));
    }),
    t('v.rock', v, p, 'Boulder', '바위', (c) {
      _poly(c, [10, 40, 18, 18, 38, 12, 54, 28, 50, 50, 26, 54], _stone);
      c.drawLine(
        const Offset(22, 24),
        const Offset(36, 20),
        _line(_shade(_stone, 0.4), 3),
      );
    }),
    t('v.stump', v, p, 'Stump', '그루터기', (c) {
      _disc(c, 32, 32, 18, _woodDark);
      _disc(c, 32, 32, 13, const Color(0xFFC3A57C));
      c.drawCircle(const Offset(32, 32), 7, _line(_wood, 1.5));
    }),
    t('v.log', v, p, 'Log', '통나무', (c) {
      _box(c, const Rect.fromLTWH(6, 24, 52, 17), _wood, radius: 8);
      _disc(c, 51, 32.5, 6, const Color(0xFFC3A57C));
    }),
    t('v.cart', v, p, 'Cart', '수레', (c) {
      for (final (x, y) in const [
        (14.0, 8.0),
        (38.0, 8.0),
        (14.0, 46.0),
        (38.0, 46.0),
      ]) {
        _box(c, Rect.fromLTWH(x, y, 14, 9), _ink);
      }
      _box(c, const Rect.fromLTWH(8, 17, 48, 29), _wood);
      c.drawLine(const Offset(56, 32), const Offset(63, 32), _line(_ink, 4));
    }),
    t('v.well', v, p, 'Well', '우물', (c) {
      _disc(c, 32, 32, 22, _stone);
      _disc(c, 32, 32, 14, _ink);
      _box(c, const Rect.fromLTWH(6, 29, 52, 6), _wood);
    }),
    for (final (id, en, ko, color) in const [
      ('red', 'Red stall', '붉은 노점', Color(0xFF99584A)),
      ('blue', 'Blue stall', '푸른 노점', Color(0xFF546B80)),
      ('green', 'Green stall', '초록 노점', Color(0xFF5F7D55)),
    ])
      t('v.stall.$id', v, p, en, ko, (c) => _stall(c, color)),
    t('v.hay', v, p, 'Haystack', '건초 더미', (c) {
      _disc(c, 32, 32, 23, const Color(0xFFC6AB5F));
      for (var i = 0; i < 10; i++) {
        final a = i * math.pi / 5;
        c.drawLine(
          const Offset(32, 32),
          Offset(32 + 20 * math.cos(a), 32 + 20 * math.sin(a)),
          _line(const Color(0xFF8F7738), 1.5),
        );
      }
    }),
    t('v.bench', v, p, 'Bench', '긴 의자', (c) {
      _box(c, const Rect.fromLTWH(8, 26, 48, 12), _wood);
      _box(c, const Rect.fromLTWH(8, 20, 48, 5), _woodDark);
    }),
    t('v.sign', v, p, 'Signpost', '이정표', (c) {
      _box(c, const Rect.fromLTWH(29, 30, 6, 28), _woodDark);
      _poly(c, [12, 12, 46, 12, 56, 22, 46, 32, 12, 32], _wood);
    }),
    t('v.lamp', v, p, 'Street lamp', '가로등', (c) {
      c.drawCircle(const Offset(32, 32), 22, _fill(const Color(0x55E8C96A)));
      _disc(c, 32, 32, 9, _metal);
      _disc(c, 32, 32, 4, const Color(0xFFF1DE9A));
    }),
    t('v.boat', v, p, 'Boat', '나룻배', (c) {
      _poly(c, [4, 32, 16, 18, 46, 18, 60, 32, 46, 46, 16, 46], _wood);
      _box(c, const Rect.fromLTWH(20, 20, 6, 24), _woodDark);
      _box(c, const Rect.fromLTWH(38, 20, 6, 24), _woodDark);
    }),
    t('v.tent', v, p, 'Tent', '천막', (c) {
      _poly(c, [6, 12, 58, 12, 58, 32, 6, 32], const Color(0xFFCFC3A5));
      _poly(c, [6, 32, 58, 32, 58, 52, 6, 52], const Color(0xFFAE9F80));
      c.drawLine(
        const Offset(2, 32),
        const Offset(62, 32),
        _line(_woodDark, 3),
      );
    }),
    t('v.grave', v, p, 'Grave', '무덤', (c) {
      _box(
        c,
        const Rect.fromLTWH(20, 24, 24, 34),
        const Color(0xFF7D6A52),
        radius: 10,
      );
      _box(c, const Rect.fromLTWH(22, 8, 20, 14), _stone, radius: 6);
    }),
    t('v.woodpile', v, p, 'Woodpile', '장작더미', (c) {
      for (var y = 20.0; y <= 46; y += 13) {
        for (var x = 16.0; x <= 50; x += 16) {
          _disc(c, x, y, 7, const Color(0xFFC3A57C));
        }
      }
    }),
    t('v.sack', v, p, 'Sacks', '자루', (c) {
      _disc(c, 24, 36, 14, const Color(0xFFC0A97D));
      _disc(c, 42, 30, 12, const Color(0xFFAD956A));
      c.drawLine(const Offset(18, 30), const Offset(30, 30), _line(_ink, 2));
    }),
  ];
}

final List<BuiltinTile> builtinTiles = _build();
