import 'dart:collection';

import 'geometry.dart';
import 'json.dart';

/// The three tile layers, listed from bottom to top.
enum MapLayer {
  /// Ground tiles.
  floor,

  /// Walls and other structures.
  structure,

  /// Furniture and small objects.
  prop,
}

/// A tile placed on the map together with its orientation.
final class Cell {
  /// Creates a cell; [turns] counts clockwise quarter turns (0 to 3).
  Cell(this.tile, {this.turns = 0, this.flipX = false, this.flipY = false}) {
    if (tile.isEmpty) throw ArgumentError.value(tile, 'tile', 'is empty');
    RangeError.checkValueInInterval(turns, 0, 3, 'turns');
  }

  /// Reads the output of [toJson].
  factory Cell.fromJson(Object? source) {
    final json = asObject(source, 'cell');
    return Cell(
      asString(json['t'], 'cell.t'),
      turns: asInt(json['r'] ?? 0, 'cell.r', min: 0, max: 3),
      flipX: asFlag(json['x'], 'cell.x'),
      flipY: asFlag(json['y'], 'cell.y'),
    );
  }

  /// Tile id from a tileset.
  final String tile;

  /// Clockwise quarter turns.
  final int turns;

  /// Mirrored left to right.
  final bool flipX;

  /// Mirrored top to bottom.
  final bool flipY;

  /// Returns a copy with the given fields replaced.
  Cell copyWith({String? tile, int? turns, bool? flipX, bool? flipY}) => Cell(
        tile ?? this.tile,
        turns: turns ?? this.turns,
        flipX: flipX ?? this.flipX,
        flipY: flipY ?? this.flipY,
      );

  /// Compact form used inside a map document.
  Map<String, Object?> toJson() => {
        't': tile,
        if (turns != 0) 'r': turns,
        if (flipX) 'x': true,
        if (flipY) 'y': true,
      };

  @override
  bool operator ==(Object other) =>
      other is Cell &&
      other.tile == tile &&
      other.turns == turns &&
      other.flipX == flipX &&
      other.flipY == flipY;

  @override
  int get hashCode => Object.hash(tile, turns, flipX, flipY);

  @override
  String toString() => 'Cell(${toJson()})';
}

/// An immutable map: three tile layers and a fog mask, stored row by row.
final class TileMap {
  TileMap._(this.width, this.height, this._layers, this.fog);

  /// Creates an empty map with no fog.
  factory TileMap(int width, int height) {
    RangeError.checkValueInInterval(width, 1, maxSide, 'width');
    RangeError.checkValueInInterval(height, 1, maxSide, 'height');
    final area = width * height;
    return TileMap._(
      width,
      height,
      List.unmodifiable([
        for (final _ in MapLayer.values)
          List<Cell?>.unmodifiable(List<Cell?>.filled(area, null)),
      ]),
      List.unmodifiable(List.filled(area, false)),
    );
  }

  /// Reads the output of [toJson].
  factory TileMap.fromJson(Object? source) {
    final json = asObject(source, 'map');
    checkVersion(json);
    final width = asInt(json['width'], 'width', min: 1, max: maxSide);
    final height = asInt(json['height'], 'height', min: 1, max: maxSide);
    final layers = asObject(json['layers'], 'layers');
    final area = width * height;
    return TileMap._(
      width,
      height,
      List.unmodifiable([
        for (final layer in MapLayer.values)
          _decodeRuns<Cell?>(layers[layer.name], area, layer.name,
              (value) => value == null ? null : Cell.fromJson(value)),
      ]),
      _decodeRuns<bool>(json['fog'], area, 'fog', (value) {
        if (value == 0) return false;
        if (value == 1) return true;
        throw const FormatException('fog values must be 0 or 1');
      }),
    );
  }

  /// Largest accepted width or height, in cells.
  static const maxSide = 512;

  /// Number of columns.
  final int width;

  /// Number of rows.
  final int height;

  final List<List<Cell?>> _layers;

  /// Row-major fog mask; `true` means hidden. Unmodifiable.
  final List<bool> fog;

  /// Row-major cells of [layer]. Unmodifiable.
  List<Cell?> layer(MapLayer layer) => _layers[layer.index];

  /// Whether [point] lies on the map.
  bool contains(GridPoint point) =>
      point.x >= 0 && point.y >= 0 && point.x < width && point.y < height;

  /// Row-major index of [point], which must lie on the map.
  int indexOf(GridPoint point) {
    if (!contains(point)) {
      throw ArgumentError.value(point, 'point', 'is outside the map');
    }
    return point.y * width + point.x;
  }

  /// The tile at [point] on [layer], or `null` when empty.
  Cell? cellAt(MapLayer layer, GridPoint point) =>
      _layers[layer.index][indexOf(point)];

  /// Whether [point] is covered by fog.
  bool isFogged(GridPoint point) => fog[indexOf(point)];

  /// Like [copyWith], but takes ownership of the given lists instead of copying
  /// them. The caller must not change them afterwards.
  TileMap _adopt({Map<MapLayer, List<Cell?>>? layers, List<bool>? fog}) =>
      TileMap._(
        width,
        height,
        List.unmodifiable([
          for (final layer in MapLayer.values)
            layers?[layer] == null
                ? _layers[layer.index]
                : UnmodifiableListView<Cell?>(layers![layer]!),
        ]),
        fog == null ? this.fog : UnmodifiableListView<bool>(fog),
      );

  /// Returns a copy with whole layers or the fog mask replaced.
  TileMap copyWith({Map<MapLayer, List<Cell?>>? layers, List<bool>? fog}) {
    final area = width * height;
    for (final list in [...?layers?.values, if (fog != null) fog]) {
      if (list.length != area) {
        throw ArgumentError('A layer must hold exactly $area entries');
      }
    }
    return TileMap._(
      width,
      height,
      List.unmodifiable([
        for (final layer in MapLayer.values)
          layers?[layer] == null
              ? _layers[layer.index]
              : List<Cell?>.unmodifiable(layers![layer]!),
      ]),
      fog == null ? this.fog : List.unmodifiable(fog),
    );
  }

  /// JSON form with run-length encoded layers: `[count, value]` pairs.
  Map<String, Object?> toJson() => {
        'version': 1,
        'width': width,
        'height': height,
        'layers': {
          for (final layer in MapLayer.values)
            layer.name: _encodeRuns<Cell?>(
                _layers[layer.index], (cell) => cell?.toJson()),
        },
        'fog': _encodeRuns<bool>(fog, (hidden) => hidden ? 1 : 0),
      };
}

/// Package-internal: [TileMap._adopt] for lists the caller just created.
TileMap adoptLists(TileMap map,
        {Map<MapLayer, List<Cell?>>? layers, List<bool>? fog}) =>
    map._adopt(layers: layers, fog: fog);

List<Object?> _encodeRuns<T>(List<T> values, Object? Function(T) encode) {
  final runs = <Object?>[];
  var start = 0;
  for (var i = 1; i <= values.length; i++) {
    if (i == values.length || values[i] != values[start]) {
      runs.add([i - start, encode(values[start])]);
      start = i;
    }
  }
  return runs;
}

List<T> _decodeRuns<T>(
    Object? source, int length, String what, T Function(Object?) decode) {
  final values = <T>[];
  for (final entry in asList(source, what)) {
    final run = asList(entry, '$what run');
    if (run.length != 2) throw FormatException('$what run must have 2 items');
    // The upper bound stops a tiny document from allocating huge lists.
    final count =
        asInt(run[0], '$what count', min: 1, max: length - values.length);
    final value = decode(run[1]);
    for (var i = 0; i < count; i++) {
      values.add(value);
    }
  }
  if (values.length != length) {
    throw FormatException('$what covers ${values.length} of $length cells');
  }
  return List.unmodifiable(values);
}
