import 'package:rpgmap_core/rpgmap_core.dart';
import 'package:test/test.dart';

void main() {
  TileMap dot(TileMap map, int x) =>
      paint(map, MapLayer.floor, [GridPoint(x, 0)], Cell('t'));

  test('undo and redo restore cells and fog', () {
    final a = TileMap(3, 1);
    final b = paintFog(dot(a, 1), const [GridPoint(2, 0)], hidden: true);
    final history = History().record(a, b);
    final undone = history.undo(b)!;
    expect(undone.map.toJson(), a.toJson());
    expect(undone.history.redoCount, 1);
    expect(undone.history.redo(undone.map)!.map.toJson(), b.toJson());
    expect(undone.history.record(a, dot(a, 0)).redoCount, 0);
  });

  test('empty steps and empty stacks', () {
    final map = TileMap(2, 2);
    final history = History().record(map, map);
    expect(history.undoCount, 0);
    expect(history.undo(map), isNull);
    expect(history.redo(map), isNull);
    expect(() => History(limit: 0), throwsArgumentError);
  });

  test('keeps the latest 50 steps', () {
    var map = TileMap(60, 1);
    var history = History();
    for (var x = 0; x < 60; x++) {
      final next = dot(map, x);
      history = history.record(map, next);
      map = next;
    }
    expect(history.undoCount, 50);
    while (history.undoCount > 0) {
      (history: history, map: map) = history.undo(map)!;
    }
    expect(map.layer(MapLayer.floor).where((c) => c != null), hasLength(10));
  });

  test('a resize is undoable', () {
    final a = dot(TileMap(3, 1), 2);
    final b = resizeMap(a, 1, 1, ResizeAnchor.topLeft);
    final step = History().record(a, b).undo(b)!;
    expect(step.map.toJson(), a.toJson());
    expect(step.history.redo(step.map)!.map.width, 1);
  });
}
