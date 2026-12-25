import 'package:rpgmap_core/rpgmap_core.dart';

/// A named map with its display options.
class MapDocument {
  const MapDocument({
    required this.id,
    required this.name,
    required this.map,
    required this.updated,
    this.showGrid = true,
    this.showNumbers = false,
  });

  factory MapDocument.fromJson(Object? source) {
    if (source case {
      'id': final String id,
      'name': final String name,
      'updated': final int updated,
      'map': final Object map,
    }) {
      return MapDocument(
        id: id,
        name: name,
        map: TileMap.fromJson(map),
        updated: DateTime.fromMillisecondsSinceEpoch(updated),
        showGrid: source['grid'] != false,
        showNumbers: source['numbers'] == true,
      );
    }
    throw const FormatException('Not a map document');
  }

  final String id;
  final String name;
  final TileMap map;
  final DateTime updated;
  final bool showGrid;
  final bool showNumbers;

  MapDocument copyWith({
    String? id,
    String? name,
    TileMap? map,
    DateTime? updated,
    bool? showGrid,
    bool? showNumbers,
  }) => MapDocument(
    id: id ?? this.id,
    name: name ?? this.name,
    map: map ?? this.map,
    updated: updated ?? this.updated,
    showGrid: showGrid ?? this.showGrid,
    showNumbers: showNumbers ?? this.showNumbers,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'updated': updated.millisecondsSinceEpoch,
    'grid': showGrid,
    'numbers': showNumbers,
    'map': map.toJson(),
  };
}

String newId() => DateTime.now().microsecondsSinceEpoch.toRadixString(36);
