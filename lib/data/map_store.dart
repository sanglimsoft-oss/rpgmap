import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:rpgmap_core/rpgmap_core.dart';

import 'map_document.dart';

typedef CustomTile = ({TileDefinition tile, Uint8List png});

/// On-device storage for maps, imported tiles and small flags.
abstract class MapStore {
  Future<List<MapDocument>> loadMaps();
  Future<void> saveMap(MapDocument document);
  Future<void> deleteMap(String id);
  Future<List<CustomTile>> loadTiles();
  Future<void> addTiles(List<CustomTile> tiles);
  Future<void> deleteTile(String id);
  Future<bool> guideSeen();
  Future<void> setGuideSeen();
}

class MemoryMapStore implements MapStore {
  MemoryMapStore({this.seenGuide = false, List<MapDocument> maps = const []})
    : maps = {for (final map in maps) map.id: map};

  final Map<String, MapDocument> maps;
  final List<CustomTile> tiles = [];
  bool seenGuide;

  @override
  Future<List<MapDocument>> loadMaps() async =>
      maps.values.toList()..sort((a, b) => b.updated.compareTo(a.updated));

  @override
  Future<void> saveMap(MapDocument document) async =>
      maps[document.id] = document;

  @override
  Future<void> deleteMap(String id) async => maps.remove(id);

  @override
  Future<List<CustomTile>> loadTiles() async => List.of(tiles);

  @override
  Future<void> addTiles(List<CustomTile> added) async => tiles.addAll(added);

  @override
  Future<void> deleteTile(String id) async =>
      tiles.removeWhere((t) => t.tile.id == id);

  @override
  Future<bool> guideSeen() async => seenGuide;

  @override
  Future<void> setGuideSeen() async => seenGuide = true;
}

/// Stores `maps/<id>.json` and `custom_tiles/` under the app's folder.
class FileMapStore implements MapStore {
  FileMapStore(this._root);

  final Future<Directory> Function() _root;

  // Writes are chained so two saves never interleave on the same file.
  Future<void> _queue = Future.value();

  Future<void> _enqueue(Future<void> Function() job) {
    final next = _queue.then((_) => job());
    _queue = next.catchError((Object _) {});
    return next;
  }

  Future<Directory> _dir(String name) async =>
      Directory('${(await _root()).path}/$name').create(recursive: true);

  Future<void> _write(File file, List<int> bytes) async {
    final temp = File('${file.path}.tmp');
    await temp.writeAsBytes(bytes, flush: true);
    await temp.rename(file.path);
  }

  @override
  Future<List<MapDocument>> loadMaps() async {
    await _queue;
    final result = <MapDocument>[];
    await for (final entry in (await _dir('maps')).list()) {
      if (entry is! File || !entry.path.endsWith('.json')) continue;
      try {
        result.add(
          MapDocument.fromJson(jsonDecode(await entry.readAsString())),
        );
      } on Object {
        // A damaged file is left in place and skipped. Errors are caught too:
        // an out-of-range date throws a RangeError, not an Exception.
      }
    }
    return result..sort((a, b) => b.updated.compareTo(a.updated));
  }

  @override
  Future<void> saveMap(MapDocument document) => _enqueue(() async {
    await _write(
      File('${(await _dir('maps')).path}/${document.id}.json'),
      utf8.encode(jsonEncode(document.toJson())),
    );
  });

  @override
  Future<void> deleteMap(String id) => _enqueue(() async {
    final file = File('${(await _dir('maps')).path}/$id.json');
    if (await file.exists()) await file.delete();
  });

  Future<List<TileDefinition>> _index() async {
    final file = File('${(await _dir('custom_tiles')).path}/tiles.json');
    if (!await file.exists()) return [];
    try {
      return Tileset.fromJson(jsonDecode(await file.readAsString())).tiles
          .toList();
    } on Object {
      // Kept aside so the next import does not overwrite what is left of it.
      await file.rename('${file.path}.bad');
      return [];
    }
  }

  Future<void> _writeIndex(List<TileDefinition> tiles) async => _write(
    File('${(await _dir('custom_tiles')).path}/tiles.json'),
    utf8.encode(jsonEncode(Tileset(name: 'custom', tiles: tiles).toJson())),
  );

  @override
  Future<List<CustomTile>> loadTiles() async {
    await _queue;
    final folder = (await _dir('custom_tiles')).path;
    final result = <CustomTile>[];
    for (final tile in await _index()) {
      final file = File('$folder/${tile.image}');
      if (await file.exists()) {
        result.add((tile: tile, png: await file.readAsBytes()));
      }
    }
    return result;
  }

  @override
  Future<void> addTiles(List<CustomTile> added) => _enqueue(() async {
    final folder = (await _dir('custom_tiles')).path;
    for (final item in added) {
      await _write(File('$folder/${item.tile.image}'), item.png);
    }
    await _writeIndex([...await _index(), for (final item in added) item.tile]);
  });

  @override
  Future<void> deleteTile(String id) => _enqueue(() async {
    final folder = (await _dir('custom_tiles')).path;
    final tiles = await _index();
    for (final tile in tiles.where((t) => t.id == id)) {
      final file = File('$folder/${tile.image}');
      if (await file.exists()) await file.delete();
    }
    await _writeIndex([...tiles.where((t) => t.id != id)]);
  });

  @override
  Future<bool> guideSeen() async =>
      File('${(await _root()).path}/guide_seen').exists();

  @override
  Future<void> setGuideSeen() async {
    await File('${(await _root()).path}/guide_seen').create(recursive: true);
  }
}
