import 'package:rpgmap_core/rpgmap_core.dart';
import 'package:test/test.dart';

void main() {
  // 5 x 1 strip with tiles 0..4.
  TileMap strip() {
    var map = TileMap(5, 1);
    for (var x = 0; x < 5; x++) {
      map = paint(map, MapLayer.floor, [GridPoint(x, 0)], Cell('$x'));
    }
    return map;
  }

  List<String?> tiles(TileMap map) =>
      [for (final cell in map.layer(MapLayer.floor)) cell?.tile];

  test('anchor decides which side is cut', () {
    expect(tiles(resizeMap(strip(), 2, 1, ResizeAnchor.topLeft)), ['0', '1']);
    expect(tiles(resizeMap(strip(), 2, 1, ResizeAnchor.right)), ['3', '4']);
    // Center: offset is -3 ~/ 2 = -1.
    expect(tiles(resizeMap(strip(), 2, 1, ResizeAnchor.center)), ['1', '2']);
  });

  test('growing then shrinking restores the map', () {
    for (final anchor in ResizeAnchor.values) {
      final grown = resizeMap(strip(), 8, 4, anchor);
      final back = resizeMap(grown, 5, 1, anchor);
      expect(tiles(back), tiles(strip()), reason: anchor.name);
    }
  });

  test('preview counts what is cut', () {
    var map = paintFog(strip(), const [GridPoint(4, 0)], hidden: true);
    map = paint(map, MapLayer.prop, const [GridPoint(4, 0)], Cell('p'));
    expect(previewResize(map, 2, 1, ResizeAnchor.left),
        (cells: 3, tiles: 4, fogged: 1));
    expect(previewResize(map, 9, 9, ResizeAnchor.center),
        (cells: 0, tiles: 0, fogged: 0));
    expect(() => resizeMap(map, 0, 1, ResizeAnchor.top), throwsRangeError);
  });
}
