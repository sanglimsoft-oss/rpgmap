import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpgmap/app.dart';
import 'package:rpgmap/data/map_document.dart';
import 'package:rpgmap/data/map_store.dart';
import 'package:rpgmap/features/editor/editor_controller.dart';
import 'package:rpgmap/features/export/export_page.dart';
import 'package:rpgmap/providers.dart';
import 'package:rpgmap/tiles/builtin_tiles.dart';
import 'package:rpgmap_core/rpgmap_core.dart';

MapDocument _document([String name = 'Cellar']) => MapDocument(
  id: 'a',
  name: name,
  map: TileMap(10, 10),
  updated: DateTime(2026),
);

Future<void> _pump(
  WidgetTester tester,
  MemoryMapStore store, {
  Locale locale = const Locale('en'),
}) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.localesTestValue = [locale];
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [storeProvider.overrideWithValue(store)],
      child: const App(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('built-in tile ids are unique and both sets are filled', () {
    final ids = {for (final tile in builtinTiles) tile.id};
    expect(ids.length, builtinTiles.length);
    for (final set in TileSet.values) {
      expect(
        builtinTiles.where((t) => t.set == set).length,
        greaterThanOrEqualTo(80),
      );
    }
  });

  test('a drag is one undo step and a second finger cancels it', () {
    final controller = EditorController(_document());
    controller.startStroke(const GridPoint(0, 0));
    controller.moveStroke(const GridPoint(3, 0));
    controller.endStroke();
    expect(controller.map.layer(MapLayer.floor).nonNulls.length, 4);
    controller.undo();
    expect(controller.map.layer(MapLayer.floor).nonNulls, isEmpty);
    controller.startStroke(const GridPoint(1, 1));
    controller.cancelStroke();
    expect(controller.map.layer(MapLayer.floor).nonNulls, isEmpty);
    expect(controller.canUndo, isFalse);
  });

  test('export file names are safe', () {
    expect(exportFileName('a/b:c', 'png'), 'a_b_c.png');
    expect(exportFileName('..', 'pdf'), 'map.pdf');
  });

  test('maps survive a restart and damaged files are skipped', () async {
    final root = await Directory.systemTemp.createTemp('rpgmap');
    addTearDown(() => root.delete(recursive: true));
    final controller = EditorController(_document());
    controller.startStroke(const GridPoint(2, 3));
    controller.endStroke();
    await FileMapStore(() async => root).saveMap(controller.document);

    File('${root.path}/maps/broken.json').writeAsStringSync('{"id":');
    File('${root.path}/maps/date.json').writeAsStringSync(
      '{"id":"d","name":"d","updated":9000000000000000000,"map":{}}',
    );
    Directory('${root.path}/custom_tiles').createSync();
    File('${root.path}/custom_tiles/tiles.json').writeAsBytesSync([0xff, 0]);

    final reopened = FileMapStore(() async => root);
    final maps = await reopened.loadMaps();
    expect(maps.single.map.layer(MapLayer.floor).nonNulls, hasLength(1));
    expect(await reopened.loadTiles(), isEmpty);
    expect(
      File('${root.path}/custom_tiles/tiles.json.bad').existsSync(),
      isTrue,
    );
  });

  testWidgets('create a map, see the guide once, draw and save', (
    tester,
  ) async {
    final store = MemoryMapStore();
    await _pump(tester, store);
    await tester.tap(find.text('New map'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('How to draw'), findsOneWidget);
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('map-canvas')));
    await tester.pump(const Duration(seconds: 2));
    expect(store.seenGuide, isTrue);
    expect(
      store.maps.values.single.map.layer(MapLayer.floor).nonNulls,
      hasLength(1),
    );
    expect(tester.takeException(), isNull);
  });

  for (final locale in const [Locale('en'), Locale('ko')]) {
    testWidgets('no overflow on a small screen ($locale)', (tester) async {
      final name = locale.languageCode == 'ko'
          ? '아주 긴 지하 던전 이름 ' * 3
          : 'A very long underground dungeon name ' * 2;
      final store = MemoryMapStore(seenGuide: true, maps: [_document(name)]);
      await _pump(tester, store, locale: locale);
      expect(tester.takeException(), isNull);
      await tester.tap(find.textContaining(name.substring(0, 6)).first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byIcon(Icons.ios_share));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(
        find.text(locale.languageCode == 'ko' ? '지도 설정' : 'Map settings'),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
