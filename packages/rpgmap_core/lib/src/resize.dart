import 'geometry.dart';
import 'map.dart';

/// The part of the map that stays in place while resizing.
enum ResizeAnchor {
  /// Top left corner.
  topLeft(0, 0),

  /// Middle of the top edge.
  top(1, 0),

  /// Top right corner.
  topRight(2, 0),

  /// Middle of the left edge.
  left(0, 1),

  /// Center of the map.
  center(1, 1),

  /// Middle of the right edge.
  right(2, 1),

  /// Bottom left corner.
  bottomLeft(0, 2),

  /// Middle of the bottom edge.
  bottom(1, 2),

  /// Bottom right corner.
  bottomRight(2, 2);

  const ResizeAnchor(this._x, this._y);

  final int _x;
  final int _y;

  /// Where the old top left cell lands in the new grid.
  GridPoint offset(int oldWidth, int oldHeight, int newWidth, int newHeight) =>
      // Truncating toward zero makes growing and then shrinking lossless.
      GridPoint(
          (newWidth - oldWidth) * _x ~/ 2, (newHeight - oldHeight) * _y ~/ 2);
}

/// What a resize would cut off.
typedef ResizeLoss = ({int cells, int tiles, int fogged});

/// Counts cut positions, placed tiles (all layers) and fogged positions.
ResizeLoss previewResize(
    TileMap map, int width, int height, ResizeAnchor anchor) {
  final shift = anchor.offset(map.width, map.height, width, height);
  var cells = 0, tiles = 0, fogged = 0;
  for (var y = 0; y < map.height; y++) {
    for (var x = 0; x < map.width; x++) {
      final nx = x + shift.x, ny = y + shift.y;
      if (nx >= 0 && ny >= 0 && nx < width && ny < height) continue;
      final index = y * map.width + x;
      cells++;
      if (map.fog[index]) fogged++;
      for (final layer in MapLayer.values) {
        if (map.layer(layer)[index] != null) tiles++;
      }
    }
  }
  return (cells: cells, tiles: tiles, fogged: fogged);
}

/// Grows or shrinks [map] around [anchor]; new cells are empty and unfogged.
TileMap resizeMap(TileMap map, int width, int height, ResizeAnchor anchor) {
  final blank = TileMap(width, height);
  final shift = anchor.offset(map.width, map.height, width, height);

  List<T> move<T>(List<T> source, T empty) {
    final target = List<T>.filled(width * height, empty);
    for (var y = 0; y < height; y++) {
      final oy = y - shift.y;
      if (oy < 0 || oy >= map.height) continue;
      for (var x = 0; x < width; x++) {
        final ox = x - shift.x;
        if (ox < 0 || ox >= map.width) continue;
        target[y * width + x] = source[oy * map.width + ox];
      }
    }
    return target;
  }

  return blank.copyWith(
    layers: {
      for (final layer in MapLayer.values)
        layer: move<Cell?>(map.layer(layer), null),
    },
    fog: move(map.fog, false),
  );
}
