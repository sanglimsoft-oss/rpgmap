import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:rpgmap_core/rpgmap_core.dart';

import '../../core/l10n.dart';
import '../../render/map_renderer.dart';
import '../../tiles/tile_library.dart';
import 'editor_controller.dart';

/// The zoomable map: one finger uses the tool, two fingers move and zoom.
class MapCanvas extends StatefulWidget {
  const MapCanvas({super.key, required this.controller, required this.library});

  final EditorController controller;
  final TileLibrary library;

  @override
  State<MapCanvas> createState() => _MapCanvasState();
}

class _MapCanvasState extends State<MapCanvas> {
  static const _minCell = 3.0, _maxCell = 192.0;

  double _cell = 0;
  Offset _origin = Offset.zero;
  Size _size = Size.zero;
  final Map<int, Offset> _pointers = {};

  /// Set once a gesture became a two-finger move, until all fingers lift.
  bool _moving = false;

  final _labels = CellLabels();

  @override
  void dispose() {
    _labels.dispose();
    super.dispose();
  }

  GridPoint _point(Offset position) {
    final local = (position - _origin) / _cell;
    return GridPoint(local.dx.floor(), local.dy.floor());
  }

  void _fit() {
    final map = widget.controller.map;
    _cell = (math.min(
      (_size.width - 16) / map.width,
      (_size.height - 16) / map.height,
    )).clamp(_minCell, 64.0);
    _origin = Offset(
      (_size.width - map.width * _cell) / 2,
      (_size.height - map.height * _cell) / 2,
    );
  }

  void _zoom(double factor, Offset focus) {
    final next = (_cell * factor).clamp(_minCell, _maxCell);
    _origin = focus - (focus - _origin) * (next / _cell);
    _cell = next;
  }

  void _down(PointerDownEvent event) {
    _pointers[event.pointer] = event.localPosition;
    if (_pointers.length == 1) {
      _moving = false;
      widget.controller.startStroke(_point(event.localPosition));
    } else {
      _moving = true;
      widget.controller.cancelStroke();
    }
  }

  (Offset, double) _spread() {
    final points = _pointers.values.take(2).toList();
    final center = (points.first + points.last) / 2;
    return (center, (points.first - points.last).distance);
  }

  void _move(PointerMoveEvent event) {
    final old = _pointers[event.pointer];
    if (old == null) return;
    if (_pointers.length == 1) {
      _pointers[event.pointer] = event.localPosition;
      if (widget.controller.tool == EditTool.pan) {
        setState(() => _origin += event.localPosition - old);
      } else if (!_moving) {
        widget.controller.moveStroke(_point(event.localPosition));
      }
      return;
    }
    final (oldCenter, oldDistance) = _spread();
    _pointers[event.pointer] = event.localPosition;
    final (center, distance) = _spread();
    setState(() {
      _origin += center - oldCenter;
      if (oldDistance > 0) _zoom(distance / oldDistance, center);
    });
  }

  void _up(PointerEvent event) {
    if (_pointers.remove(event.pointer) == null) return;
    if (_pointers.isEmpty) {
      if (event is PointerCancelEvent) {
        widget.controller.cancelStroke();
      } else if (!_moving) {
        widget.controller.endStroke();
      }
      _moving = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _size = constraints.biggest;
        if (_cell == 0) _fit();
        return Stack(
          children: [
            Positioned.fill(
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: _down,
                onPointerMove: _move,
                onPointerUp: _up,
                onPointerCancel: _up,
                onPointerSignal: (event) {
                  if (event is PointerScrollEvent) {
                    setState(() {
                      _zoom(
                        event.scrollDelta.dy > 0 ? 0.9 : 1.1,
                        event.localPosition,
                      );
                    });
                  }
                },
                child: ClipRect(
                  child: CustomPaint(
                    key: const Key('map-canvas'),
                    painter: _MapPainter(
                      widget.controller,
                      widget.library,
                      _cell,
                      _origin,
                      Theme.of(context).colorScheme.primary,
                      _labels,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 8,
              bottom: 8,
              child: IconButton.filledTonal(
                tooltip: context.tr('Fit map to screen', '지도 전체 보기'),
                icon: const Icon(Icons.fit_screen_outlined),
                onPressed: () => setState(_fit),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MapPainter extends CustomPainter {
  _MapPainter(
    this.controller,
    this.library,
    this.cell,
    this.origin,
    this.accent,
    this.labels,
  ) : map = controller.map,
      selection = controller.selection,
      grid = controller.document.showGrid,
      numbers = controller.document.showNumbers,
      super(repaint: controller);

  final EditorController controller;
  final TileLibrary library;
  final double cell;
  final Offset origin;
  final Color accent;
  final CellLabels labels;
  final TileMap map;
  final GridRect? selection;
  final bool grid;
  final bool numbers;

  @override
  void paint(Canvas canvas, Size size) {
    final map = controller.map;
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    // Only the cells on screen are drawn.
    final left = (-origin.dx / cell).floor().clamp(0, map.width);
    final top = (-origin.dy / cell).floor().clamp(0, map.height);
    final right = ((size.width - origin.dx) / cell).ceil().clamp(0, map.width);
    final bottom = ((size.height - origin.dy) / cell).ceil().clamp(
      0,
      map.height,
    );
    paintMap(
      canvas,
      map,
      library,
      cell: cell,
      area: GridRect(
        left,
        top,
        math.max(0, right - left),
        math.max(0, bottom - top),
      ),
      grid: controller.document.showGrid,
      numbers: controller.document.showNumbers,
      labels: labels,
    );
    final area = controller.selection;
    if (area != null) {
      final rect = Rect.fromLTWH(
        area.left * cell,
        area.top * cell,
        area.width * cell,
        area.height * cell,
      );
      canvas.drawRect(rect, Paint()..color = accent.withValues(alpha: 0.25));
      canvas.drawRect(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = accent,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MapPainter old) =>
      old.map != map ||
      old.cell != cell ||
      old.origin != origin ||
      old.selection != selection ||
      old.grid != grid ||
      old.numbers != numbers ||
      old.library != library ||
      old.accent != accent;
}
