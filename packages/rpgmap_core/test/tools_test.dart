import 'package:rpgmap_core/rpgmap_core.dart';
import 'package:test/test.dart';

void main() {
  final wall = Cell('wall');
  int count(TileMap map, [MapLayer layer = MapLayer.floor]) =>
      map.layer(layer).where((c) => c != null).length;

  test('Bresenham fills drag gaps', () {
    expect(line(const GridPoint(0, 0), const GridPoint(3, 1)), const [
      GridPoint(0, 0),
      GridPoint(1, 0),
      GridPoint(2, 1),
      GridPoint(3, 1),
    ]);
    expect(line(const GridPoint(2, 2), const GridPoint(2, 2)), hasLength(1));
    final map = paint(TileMap(6, 6), MapLayer.floor,
        const [GridPoint(0, 0), GridPoint(5, 5)], wall);
    expect(count(map), 6);
  });

  test('brush sizes and clipping', () {
    expect(brushCells(const [GridPoint(2, 2)], 3), hasLength(9));
    expect(brushCells(const [GridPoint(0, 0)], 2), {
      const GridPoint(0, 0),
      const GridPoint(1, 0),
      const GridPoint(0, 1),
      const GridPoint(1, 1),
    });
    expect(brushCells(const [], 1), isEmpty);
    expect(() => brushCells(const [GridPoint(0, 0)], 6), throwsRangeError);
    final map = paint(
        TileMap(5, 5), MapLayer.floor, const [GridPoint(0, 0)], wall,
        size: 5);
    expect(count(map), 9);
    expect(
        count(erase(map, MapLayer.floor, const [GridPoint(0, 0)], size: 3)), 5);
  });

  test('rectangle and flood fill', () {
    // A vertical wall splits a 5 x 3 map into 6 + 6 free cells.
    var map = fillRect(
        TileMap(5, 3),
        MapLayer.floor,
        GridRect.fromCorners(const GridPoint(2, 2), const GridPoint(2, 0)),
        wall);
    expect(count(map), 3);
    final filled =
        floodFill(map, MapLayer.floor, const GridPoint(0, 0), Cell('water'));
    expect(count(filled), 9);
    expect(filled.cellAt(MapLayer.floor, const GridPoint(4, 0)), isNull);
    expect(
        floodFill(map, MapLayer.floor, const GridPoint(2, 0), wall), same(map));
    expect(() => floodFill(map, MapLayer.floor, const GridPoint(9, 0), wall),
        throwsArgumentError);
    map = fillRect(map, MapLayer.floor, GridRect(-5, -5, 100, 100), null);
    expect(count(map), 0);
  });

  test('eyedropper, fog and copy paste', () {
    var map = paint(
        TileMap(4, 4), MapLayer.floor, const [GridPoint(0, 0)], Cell('a'));
    map = paint(map, MapLayer.prop, const [GridPoint(0, 0)], Cell('b'));
    expect(pickCell(map, const GridPoint(0, 0)),
        (layer: MapLayer.prop, cell: Cell('b')));
    expect(pickCell(map, const GridPoint(1, 1)), isNull);

    final clip = MapClip.copy(map, GridRect(0, 0, 2, 2));
    final target = fillRect(map, MapLayer.floor, GridRect(2, 2, 2, 2), wall);
    final over = clip.paste(target, const GridPoint(2, 2));
    expect(over.cellAt(MapLayer.floor, const GridPoint(2, 2)), Cell('a'));
    expect(over.cellAt(MapLayer.floor, const GridPoint(3, 3)), isNull);
    final keep =
        clip.paste(target, const GridPoint(2, 2), keepUnderEmpty: true);
    expect(keep.cellAt(MapLayer.floor, const GridPoint(3, 3)), wall);
    // Only the top left cell of the block still fits on the map.
    expect(count(clip.paste(map, const GridPoint(3, 3))), 2);

    final fogged = fillFog(map, GridRect(0, 0, 2, 2), hidden: true);
    expect(fogged.fog.where((f) => f), hasLength(4));
    final revealed = paintFog(fogged, const [GridPoint(0, 0)], hidden: false);
    expect(revealed.fog.where((f) => f), hasLength(3));
  });
}
