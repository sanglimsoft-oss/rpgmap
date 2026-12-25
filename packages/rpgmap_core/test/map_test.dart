import 'dart:convert';

import 'package:rpgmap_core/rpgmap_core.dart';
import 'package:test/test.dart';

void main() {
  test('new map is empty and bounded', () {
    final map = TileMap(3, 2);
    expect(map.layer(MapLayer.floor), everyElement(isNull));
    expect(map.fog, everyElement(isFalse));
    expect(() => TileMap(0, 1), throwsRangeError);
    expect(() => TileMap(1, TileMap.maxSide + 1), throwsRangeError);
    expect(() => map.cellAt(MapLayer.floor, const GridPoint(3, 0)),
        throwsArgumentError);
    expect(
        () => map.layer(MapLayer.floor)[0] = Cell('a'), throwsUnsupportedError);
  });

  test('JSON uses runs and round trips', () {
    var map = fillRect(
        TileMap(4, 2), MapLayer.floor, GridRect(0, 0, 3, 1), Cell('grass'));
    map = paint(map, MapLayer.prop, const [GridPoint(3, 1)],
        Cell('chest', turns: 1, flipX: true));
    map = paintFog(map, const [GridPoint(0, 1)], hidden: true);
    final json = map.toJson();
    expect((json['layers'] as Map)['floor'], [
      [
        3,
        {'t': 'grass'}
      ],
      [5, null],
    ]);
    expect(json['fog'], [
      [4, 0],
      [1, 1],
      [3, 0],
    ]);
    final back = TileMap.fromJson(jsonDecode(jsonEncode(json)));
    expect(back.toJson(), json);
    expect(back.cellAt(MapLayer.prop, const GridPoint(3, 1)),
        Cell('chest', turns: 1, flipX: true));
  });

  test('broken documents are rejected', () {
    Map<String, Object?> doc() =>
        jsonDecode(jsonEncode(TileMap(2, 2).toJson())) as Map<String, Object?>;
    expect(TileMap.fromJson(doc()..['extra'] = 1).width, 2);
    for (final broken in <Object?>[
      null,
      <Object?>[],
      doc()..['version'] = 2,
      doc()..['width'] = 100000,
      doc()..['layers'] = <String, Object?>{},
      doc()
        ..['fog'] = [
          [3, 0]
        ],
      doc()
        ..['fog'] = [
          [1000000000, 0]
        ],
      doc()
        ..['fog'] = [
          [4, 2]
        ],
    ]) {
      expect(() => TileMap.fromJson(broken), throwsFormatException,
          reason: '$broken');
    }
    expect(() => Cell.fromJson(<String, Object?>{'t': 'a', 'r': 4}),
        throwsFormatException);
    expect(
        () => Cell.fromJson(<String, Object?>{'t': ''}), throwsFormatException);
  });
}
