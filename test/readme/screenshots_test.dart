// Walks through the main screens with a made-up map. To save them for the
// README: SHOTS=1 flutter test test/readme
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpgmap/app.dart';
import 'package:rpgmap/data/map_document.dart';
import 'package:rpgmap/data/map_store.dart';
import 'package:rpgmap/providers.dart';
import 'package:rpgmap_core/rpgmap_core.dart';

import 'shot.dart';

/// Two rooms joined by a corridor, with a few props.
TileMap _dungeon() {
  var map = TileMap(12, 16);
  void floor(int left, int top, int width, int height, String tile) {
    map = fillRect(
      map,
      MapLayer.floor,
      GridRect(left, top, width, height),
      Cell(tile),
    );
  }

  void put(MapLayer layer, int x, int y, String tile, [int turns = 0]) {
    map = paint(map, layer, [GridPoint(x, y)], Cell(tile, turns: turns));
  }

  void walls(int left, int top, int right, int bottom) {
    const layer = MapLayer.structure;
    for (var x = left + 1; x < right; x++) {
      put(layer, x, top, 'd.wall.stone.straight');
      put(layer, x, bottom, 'd.wall.stone.straight');
    }
    for (var y = top + 1; y < bottom; y++) {
      put(layer, left, y, 'd.wall.stone.straight', 1);
      put(layer, right, y, 'd.wall.stone.straight', 1);
    }
    put(layer, left, top, 'd.wall.stone.corner');
    put(layer, right, top, 'd.wall.stone.corner', 1);
    put(layer, right, bottom, 'd.wall.stone.corner', 2);
    put(layer, left, bottom, 'd.wall.stone.corner', 3);
  }

  floor(1, 1, 8, 6, 'd.floor.gray');
  floor(5, 7, 1, 3, 'd.floor.dirt');
  floor(2, 10, 9, 5, 'd.floor.plank');
  walls(1, 1, 8, 6);
  walls(2, 10, 10, 14);
  put(MapLayer.structure, 5, 6, 'd.door.wood');
  put(MapLayer.structure, 5, 10, 'd.door.iron');
  put(MapLayer.structure, 7, 2, 'd.stairs.down');
  put(MapLayer.prop, 2, 2, 'd.chest');
  put(MapLayer.prop, 4, 3, 'd.table.round');
  put(MapLayer.prop, 3, 3, 'd.chair');
  put(MapLayer.prop, 2, 5, 'd.barrel');
  put(MapLayer.prop, 3, 11, 'd.bed');
  put(MapLayer.prop, 9, 11, 'd.shelf');
  put(MapLayer.prop, 8, 13, 'd.crate');
  put(MapLayer.prop, 6, 12, 'd.campfire');
  return map;
}

MapDocument _document(String id, String name, int day) => MapDocument(
  id: id,
  name: name,
  map: _dungeon(),
  updated: DateTime(2026, 12, day),
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(loadShotFonts);

  testWidgets('screenshots', (tester) async {
    usePhone(tester);
    tester.platformDispatcher.localesTestValue = [const Locale('en')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    final store = MemoryMapStore(
      seenGuide: true,
      maps: [
        _document('a', 'Old watchtower cellar', 19),
        _document('b', 'Smugglers hideout', 12),
        _document('c', 'Guild hall', 5),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [storeProvider.overrideWithValue(store)],
        child: const App(),
      ),
    );
    await _settle(tester);
    await saveShot(tester, 'home');

    await tester.tap(find.text('Old watchtower cellar').first);
    await _settle(tester);
    await saveShot(tester, 'editor');

    await tester.tap(find.byIcon(Icons.ios_share));
    await _settle(tester);
    await saveShot(tester, 'export');
  });
}
