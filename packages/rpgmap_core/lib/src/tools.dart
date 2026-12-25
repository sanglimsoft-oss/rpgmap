import 'geometry.dart';
import 'map.dart';

/// Cells on the straight line from [a] to [b], both included (Bresenham).
List<GridPoint> line(GridPoint a, GridPoint b) {
  final dx = (b.x - a.x).abs(), dy = -(b.y - a.y).abs();
  final sx = a.x < b.x ? 1 : -1, sy = a.y < b.y ? 1 : -1;
  var x = a.x, y = a.y, error = dx + dy;
  final points = <GridPoint>[];
  while (true) {
    points.add(GridPoint(x, y));
    if (x == b.x && y == b.y) return points;
    final twice = 2 * error;
    if (twice >= dy) {
      error += dy;
      x += sx;
    }
    if (twice <= dx) {
      error += dx;
      y += sy;
    }
  }
}

/// Cells covered by a square brush of [size] (1 to 5) dragged along [path].
///
/// Gaps between consecutive drag samples are filled. Even sizes extend one
/// cell further to the right and down than to the left and up.
Set<GridPoint> brushCells(List<GridPoint> path, int size) {
  RangeError.checkValueInInterval(size, 1, 5, 'size');
  final centers = <GridPoint>[
    if (path.length == 1) path.single,
    for (var i = 1; i < path.length; i++) ...line(path[i - 1], path[i]),
  ];
  final low = -((size - 1) ~/ 2), high = size ~/ 2;
  return {
    for (final c in centers)
      for (var dy = low; dy <= high; dy++)
        for (var dx = low; dx <= high; dx++) GridPoint(c.x + dx, c.y + dy),
  };
}

TileMap _set(
    TileMap map, MapLayer layer, Iterable<GridPoint> points, Cell? cell) {
  final cells = List<Cell?>.of(map.layer(layer));
  for (final point in points) {
    if (map.contains(point)) cells[map.indexOf(point)] = cell;
  }
  return adoptLists(map, layers: {layer: cells});
}

Iterable<GridPoint> _inside(TileMap map, GridRect rect) sync* {
  final area = rect.clip(map.width, map.height);
  for (var y = area.top; y < area.bottom; y++) {
    for (var x = area.left; x < area.right; x++) {
      yield GridPoint(x, y);
    }
  }
}

/// Stamps [cell] along [path]; parts outside the map are ignored.
TileMap paint(TileMap map, MapLayer layer, List<GridPoint> path, Cell cell,
        {int size = 1}) =>
    _set(map, layer, brushCells(path, size), cell);

/// Removes tiles along [path].
TileMap erase(TileMap map, MapLayer layer, List<GridPoint> path,
        {int size = 1}) =>
    _set(map, layer, brushCells(path, size), null);

/// Fills [rect], clipped to the map; a `null` [cell] clears it.
TileMap fillRect(TileMap map, MapLayer layer, GridRect rect, Cell? cell) =>
    _set(map, layer, _inside(map, rect), cell);

/// Replaces the 4-connected area of identical cells containing [start].
TileMap floodFill(TileMap map, MapLayer layer, GridPoint start, Cell? cell) {
  final source = map.layer(layer);
  final target = source[map.indexOf(start)];
  if (target == cell) return map;
  final cells = List<Cell?>.of(source);
  cells[map.indexOf(start)] = cell;
  final pending = [start];
  while (pending.isNotEmpty) {
    final p = pending.removeLast();
    for (final next in [
      GridPoint(p.x + 1, p.y),
      GridPoint(p.x - 1, p.y),
      GridPoint(p.x, p.y + 1),
      GridPoint(p.x, p.y - 1),
    ]) {
      if (!map.contains(next)) continue;
      final index = map.indexOf(next);
      if (cells[index] != target) continue;
      cells[index] = cell;
      pending.add(next);
    }
  }
  return adoptLists(map, layers: {layer: cells});
}

/// Eyedropper: the topmost tile at [point], or `null` if every layer is empty.
({MapLayer layer, Cell cell})? pickCell(TileMap map, GridPoint point) {
  for (final layer in MapLayer.values.reversed) {
    final cell = map.cellAt(layer, point);
    if (cell != null) return (layer: layer, cell: cell);
  }
  return null;
}

/// Hides ([hidden] true) or reveals cells along [path].
TileMap paintFog(TileMap map, List<GridPoint> path,
    {required bool hidden, int size = 1}) {
  final fog = List<bool>.of(map.fog);
  for (final point in brushCells(path, size)) {
    if (map.contains(point)) fog[map.indexOf(point)] = hidden;
  }
  return adoptLists(map, fog: fog);
}

/// Hides or reveals every cell in [rect].
TileMap fillFog(TileMap map, GridRect rect, {required bool hidden}) {
  final fog = List<bool>.of(map.fog);
  for (final point in _inside(map, rect)) {
    fog[map.indexOf(point)] = hidden;
  }
  return adoptLists(map, fog: fog);
}

/// A copied block of tiles. Fog is not copied.
final class MapClip {
  MapClip._(this.width, this.height, this._layers);

  /// Copies the part of [rect] that lies on [map].
  factory MapClip.copy(TileMap map, GridRect rect,
      {Set<MapLayer> layers = const {...MapLayer.values}}) {
    final area = rect.clip(map.width, map.height);
    return MapClip._(area.width, area.height, {
      for (final layer in layers)
        layer: List.unmodifiable(
            _inside(map, area).map((p) => map.cellAt(layer, p))),
    });
  }

  /// Width of the block.
  final int width;

  /// Height of the block.
  final int height;

  final Map<MapLayer, List<Cell?>> _layers;

  /// Writes the block with its top left corner at [at], clipped to the map.
  ///
  /// With [keepUnderEmpty], empty cells of the block leave tiles untouched.
  TileMap paste(TileMap map, GridPoint at, {bool keepUnderEmpty = false}) {
    final result = <MapLayer, List<Cell?>>{};
    for (final entry in _layers.entries) {
      final cells = List<Cell?>.of(map.layer(entry.key));
      for (var i = 0; i < entry.value.length; i++) {
        final point = GridPoint(at.x + i % width, at.y + i ~/ width);
        final cell = entry.value[i];
        if (!map.contains(point) || (keepUnderEmpty && cell == null)) continue;
        cells[map.indexOf(point)] = cell;
      }
      result[entry.key] = cells;
    }
    return adoptLists(map, layers: result);
  }
}
