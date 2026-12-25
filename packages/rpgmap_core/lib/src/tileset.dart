import 'json.dart';
import 'map.dart';

/// One entry of a tileset.
final class TileDefinition {
  /// Creates a definition; [image] is a relative path.
  const TileDefinition({
    required this.id,
    required this.name,
    required this.layer,
    required this.image,
    this.column = 0,
    this.row = 0,
  });

  /// Reads the output of [toJson].
  factory TileDefinition.fromJson(Object? source) {
    final json = asObject(source, 'tile');
    final id = asString(json['id'], 'tile.id');
    final image = asString(json['image'], 'tile.image');
    // Tileset files may come from strangers, so keep paths inside their folder.
    if (image.startsWith('/') ||
        image.contains(r'\') ||
        image.contains(':') ||
        image.split('/').contains('..')) {
      throw FormatException('tile.image must be a relative path: $image');
    }
    final layer = MapLayer.values.asNameMap()[json['layer']];
    if (layer == null) {
      throw FormatException('Unknown layer: ${json['layer']}');
    }
    return TileDefinition(
      id: id,
      name: json['name'] == null ? id : asString(json['name'], 'tile.name'),
      layer: layer,
      image: image,
      column: asInt(json['column'] ?? 0, 'tile.column', min: 0, max: 9999),
      row: asInt(json['row'] ?? 0, 'tile.row', min: 0, max: 9999),
    );
  }

  /// Identifier stored in map cells.
  final String id;

  /// Display name.
  final String name;

  /// Layer the tile is meant for.
  final MapLayer layer;

  /// Image file holding the tile, relative to the tileset.
  final String image;

  /// Column of the tile inside [image].
  final int column;

  /// Row of the tile inside [image].
  final int row;

  /// Returns a copy with the given fields replaced.
  TileDefinition copyWith({
    String? id,
    String? name,
    MapLayer? layer,
    String? image,
    int? column,
    int? row,
  }) =>
      TileDefinition(
        id: id ?? this.id,
        name: name ?? this.name,
        layer: layer ?? this.layer,
        image: image ?? this.image,
        column: column ?? this.column,
        row: row ?? this.row,
      );

  /// JSON form.
  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'layer': layer.name,
        'image': image,
        'column': column,
        'row': row,
      };
}

/// A named group of tiles, the content of a `tiles.json` file.
final class Tileset {
  /// Creates a tileset; tile ids must be unique.
  Tileset({required this.name, required List<TileDefinition> tiles})
      : tiles = List.unmodifiable(tiles),
        _byId = {for (final tile in tiles) tile.id: tile} {
    if (_byId.length != tiles.length) {
      throw ArgumentError('Tile ids must be unique');
    }
  }

  /// Parses decoded `tiles.json` content.
  factory Tileset.fromJson(Object? source) {
    final json = asObject(source, 'tileset');
    checkVersion(json);
    final tiles = [
      for (final tile in asList(json['tiles'], 'tiles'))
        TileDefinition.fromJson(tile),
    ];
    if ({for (final tile in tiles) tile.id}.length != tiles.length) {
      throw const FormatException('Tile ids must be unique');
    }
    return Tileset(name: asString(json['name'], 'name'), tiles: tiles);
  }

  /// Display name.
  final String name;

  /// Tiles in file order.
  final List<TileDefinition> tiles;

  final Map<String, TileDefinition> _byId;

  /// The tile with [id], or `null`.
  TileDefinition? operator [](String id) => _byId[id];

  /// Returns a copy with the given fields replaced.
  Tileset copyWith({String? name, List<TileDefinition>? tiles}) =>
      Tileset(name: name ?? this.name, tiles: tiles ?? this.tiles);

  /// JSON form.
  Map<String, Object?> toJson() => {
        'version': 1,
        'name': name,
        'tiles': [for (final tile in tiles) tile.toJson()],
      };
}

/// Pixel rectangle of one tile inside an image.
typedef TileSlice = ({
  int column,
  int row,
  int left,
  int top,
  int width,
  int height,
});

/// Cuts an image into whole tiles, row by row.
///
/// [margin] is the border around the image and [spacing] the gap between
/// tiles, both in pixels. Partial tiles at the right and bottom are dropped.
List<TileSlice> sliceGrid({
  required int imageWidth,
  required int imageHeight,
  required int tileWidth,
  required int tileHeight,
  int margin = 0,
  int spacing = 0,
}) {
  if (imageWidth < 1 || imageHeight < 1 || tileWidth < 1 || tileHeight < 1) {
    throw ArgumentError('Image and tile sizes must be positive');
  }
  if (margin < 0 || spacing < 0) {
    throw ArgumentError('Margin and spacing must not be negative');
  }
  int count(int length, int tile) {
    final usable = length - 2 * margin + spacing;
    return usable <= 0 ? 0 : usable ~/ (tile + spacing);
  }

  final columns = count(imageWidth, tileWidth);
  final rows = count(imageHeight, tileHeight);
  if (columns * rows > 10000) {
    throw ArgumentError('More than 10000 tiles; use a larger tile size');
  }
  return [
    for (var row = 0; row < rows; row++)
      for (var column = 0; column < columns; column++)
        (
          column: column,
          row: row,
          left: margin + column * (tileWidth + spacing),
          top: margin + row * (tileHeight + spacing),
          width: tileWidth,
          height: tileHeight,
        ),
  ];
}
