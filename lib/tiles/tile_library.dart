import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../data/map_store.dart';
import 'builtin_tiles.dart';

const tilePixels = 128;

/// Renders one built-in tile into a bitmap.
ui.Image renderBuiltin(BuiltinTile tile) {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder)..scale(tilePixels / tileUnit);
  canvas.clipRect(const ui.Rect.fromLTWH(0, 0, tileUnit, tileUnit));
  tile.draw(canvas);
  final picture = recorder.endRecording();
  final image = picture.toImageSync(tilePixels, tilePixels);
  picture.dispose();
  return image;
}

final Map<String, ui.Image> _builtinImages = {};
final Map<String, BuiltinTile> _builtinById = {
  for (final tile in builtinTiles) tile.id: tile,
};

/// Images for built-in tiles (drawn on demand) and imported tiles.
class TileLibrary {
  TileLibrary([this.custom = const [], this._customImages = const {}]);

  final List<CustomTile> custom;
  final Map<String, ui.Image> _customImages;

  static Future<TileLibrary> load(MapStore store) async {
    final custom = <CustomTile>[];
    final images = <String, ui.Image>{};
    for (final item in await store.loadTiles()) {
      try {
        images[item.tile.id] = await decodeImage(item.png);
        custom.add(item);
      } on Exception catch (error) {
        debugPrint('Skipped tile ${item.tile.id}: $error');
      }
    }
    return TileLibrary(custom, images);
  }

  ui.Image? image(String id) {
    final imported = _customImages[id];
    if (imported != null) return imported;
    final builtin = _builtinById[id];
    if (builtin == null) return null;
    return _builtinImages[id] ??= renderBuiltin(builtin);
  }
}

Future<ui.Image> decodeImage(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}
