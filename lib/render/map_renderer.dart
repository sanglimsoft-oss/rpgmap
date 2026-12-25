import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:rpgmap_core/rpgmap_core.dart';

import '../tiles/tile_library.dart';

/// How covered cells are drawn.
enum FogView { hidden, translucent, off }

const paperColor = Color(0xFFECE7DA);

/// Smallest cell, in pixels, on which a cell number is still readable.
const minNumberCell = 28;

/// Laid out cell numbers, kept so that panning does not lay them out again.
class CellLabels {
  double _cell = 0;
  int _columns = 0;
  final _painters = <int, TextPainter>{};

  TextPainter _at(int x, int y, int columns, double cell) {
    // Another zoom or width, or too many kept: start over.
    if (cell != _cell || columns != _columns || _painters.length > 4000) {
      dispose();
      _cell = cell;
      _columns = columns;
    }
    return _painters[y * columns + x] ??= _label(x, y, cell);
  }

  void dispose() {
    for (final painter in _painters.values) {
      painter.dispose();
    }
    _painters.clear();
  }
}

TextPainter _label(int x, int y, double cell) => TextPainter(
  text: TextSpan(
    text: pageLabel(y, x),
    style: TextStyle(
      color: const Color(0xFF202020),
      fontSize: cell * 0.18,
      height: 1.1,
    ),
  ),
  textDirection: TextDirection.ltr,
)..layout();

/// Draws the [area] cells of [map]; cell (0, 0) starts at the canvas origin.
void paintMap(
  Canvas canvas,
  TileMap map,
  TileLibrary library, {
  required double cell,
  required GridRect area,
  bool grid = true,
  bool numbers = false,
  FogView fog = FogView.translucent,
  CellLabels? labels,
}) {
  final view = area.clip(map.width, map.height);
  final bounds = Rect.fromLTWH(
    view.left * cell,
    view.top * cell,
    view.width * cell,
    view.height * cell,
  );
  canvas.drawRect(bounds, Paint()..color = paperColor);
  final paint = Paint()..filterQuality = FilterQuality.medium;
  final missing = Paint()..color = const Color(0xFFB0645C);
  final fogPaint = Paint()
    ..color = fog == FogView.hidden
        ? const Color(0xFF16181C)
        : const Color(0x99161A22);

  for (final layer in MapLayer.values) {
    final cells = map.layer(layer);
    for (var y = view.top; y < view.bottom; y++) {
      for (var x = view.left; x < view.right; x++) {
        final tile = cells[y * map.width + x];
        if (tile == null) continue;
        // The slight overdraw hides seams between scaled neighbours.
        final rect = Rect.fromLTWH(
          x * cell,
          y * cell,
          cell,
          cell,
        ).inflate(layer == MapLayer.floor ? 0.25 : 0);
        final image = library.image(tile.tile);
        if (image == null) {
          canvas.drawRect(rect.deflate(cell * 0.3), missing);
          continue;
        }
        final source = Rect.fromLTWH(
          0,
          0,
          image.width.toDouble(),
          image.height.toDouble(),
        );
        if (tile.turns == 0 && !tile.flipX && !tile.flipY) {
          canvas.drawImageRect(image, source, rect, paint);
        } else {
          canvas.save();
          canvas.translate(rect.center.dx, rect.center.dy);
          canvas.rotate(tile.turns * math.pi / 2);
          canvas.scale(tile.flipX ? -1 : 1, tile.flipY ? -1 : 1);
          canvas.drawImageRect(
            image,
            source,
            Rect.fromCenter(
              center: Offset.zero,
              width: rect.width,
              height: rect.height,
            ),
            paint,
          );
          canvas.restore();
        }
      }
    }
  }

  if (grid && cell >= 6) {
    final line = Paint()
      ..color = const Color(0x66202020)
      ..strokeWidth = math.max(1, cell / 64);
    for (var x = view.left; x <= view.right; x++) {
      canvas.drawLine(
        Offset(x * cell, bounds.top),
        Offset(x * cell, bounds.bottom),
        line,
      );
    }
    for (var y = view.top; y <= view.bottom; y++) {
      canvas.drawLine(
        Offset(bounds.left, y * cell),
        Offset(bounds.right, y * cell),
        line,
      );
    }
  }

  if (fog != FogView.off) {
    for (var y = view.top; y < view.bottom; y++) {
      for (var x = view.left; x < view.right; x++) {
        if (map.fog[y * map.width + x]) {
          canvas.drawRect(
            Rect.fromLTWH(x * cell, y * cell, cell, cell),
            fogPaint,
          );
        }
      }
    }
  }

  // Labels are skipped when they would be too small to read.
  if (numbers && cell >= minNumberCell) {
    final back = Paint()..color = const Color(0xB3FFFFFF);
    for (var y = view.top; y < view.bottom; y++) {
      for (var x = view.left; x < view.right; x++) {
        final text = labels?._at(x, y, map.width, cell) ?? _label(x, y, cell);
        final at = Offset(x * cell + 1, y * cell + 1);
        canvas.drawRect(at & text.size, back);
        text.paint(canvas, at);
        if (labels == null) text.dispose();
      }
    }
  }
}

/// Renders [area] to a bitmap with [cell] pixels per cell.
Future<ui.Image> renderMapImage(
  TileMap map,
  TileLibrary library, {
  required int cell,
  required GridRect area,
  required bool grid,
  required bool numbers,
  required FogView fog,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..translate(-area.left * cell.toDouble(), -area.top * cell.toDouble());
  paintMap(
    canvas,
    map,
    library,
    cell: cell.toDouble(),
    area: area,
    grid: grid,
    numbers: numbers,
    fog: fog,
  );
  final picture = recorder.endRecording();
  try {
    return await picture.toImage(area.width * cell, area.height * cell);
  } finally {
    picture.dispose();
  }
}
