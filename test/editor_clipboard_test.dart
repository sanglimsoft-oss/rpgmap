import 'package:flutter_test/flutter_test.dart';
import 'package:rpgmap/data/map_document.dart';
import 'package:rpgmap/features/editor/editor_controller.dart';
import 'package:rpgmap_core/rpgmap_core.dart';

void main() {
  test('a marked area is copied and pasted as one undo step', () {
    final controller = EditorController(
      MapDocument(
        id: 'a',
        name: 'Cellar',
        map: TileMap(10, 10),
        updated: DateTime(2026),
      ),
    );
    controller.startStroke(const GridPoint(1, 1));
    controller.endStroke();

    controller.tool = EditTool.select;
    controller.startStroke(const GridPoint(0, 0));
    controller.moveStroke(const GridPoint(2, 2));
    controller.endStroke();
    expect(controller.canCopy, isTrue);
    controller.copy();
    expect(controller.tool, EditTool.paste);

    controller.startStroke(const GridPoint(5, 5));
    controller.endStroke();
    final floor = controller.map.layer(MapLayer.floor);
    expect(floor.nonNulls.length, 2);
    expect(floor[6 * 10 + 6], isNotNull);

    controller.undo();
    expect(controller.map.layer(MapLayer.floor).nonNulls.length, 1);
  });

  test('a size change drops the marked area, also on undo and redo', () {
    final controller = EditorController(
      MapDocument(
        id: 'a',
        name: 'Cellar',
        map: TileMap(10, 10),
        updated: DateTime(2026),
      ),
    );
    void mark() {
      controller.tool = EditTool.select;
      controller.startStroke(const GridPoint(0, 0));
      controller.moveStroke(const GridPoint(2, 2));
      controller.endStroke();
      expect(controller.canCopy, isTrue);
    }

    mark();
    controller.replaceMap(TileMap(5, 5));
    expect(controller.canCopy, isFalse);
    mark();
    controller.undo();
    expect(controller.canCopy, isFalse);
    mark();
    controller.redo();
    expect(controller.canCopy, isFalse);
  });
}
