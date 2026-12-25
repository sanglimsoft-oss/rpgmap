# rpgmap_core

Pure Dart logic for drawing tile maps for tabletop role-playing games.

- Maps with floor, structure and prop layers, per-cell rotation and mirroring,
  and a fog mask. Saved as JSON with run-length encoded layers.
- Resizing around nine anchors, with a preview of what would be cut off.
- Brush, eraser, rectangle and flood fill, eyedropper, copy and paste.
- Undo and redo that store only changed cells (50 steps by default).
- `tiles.json` parsing and grid slicing for your own tile images.
- Page layout for printing at 1 cell = 1 inch on A4 or Letter.

## Usage

```dart
var map = TileMap(30, 20);
final before = map;
map = paint(map, MapLayer.floor, const [GridPoint(1, 1), GridPoint(8, 4)],
    Cell('stone'), size: 2);
final history = History().record(before, map);
final saved = jsonEncode(map.toJson());
final undone = history.undo(map)!.map;
final pages = PrintSettings(overlap: 1).paginate(map.width, map.height);
```

A `tiles.json` file:

```json
{
  "version": 1,
  "name": "Dungeon",
  "tiles": [
    {"id": "stone", "layer": "floor", "image": "stone.png", "column": 0, "row": 0}
  ]
}
```

## Limits

- Maps are at most 512 x 512 cells.
- No file access, image decoding or rendering: the app supplies those.
- Fog is not part of copy and paste.
- Undoing a resize keeps both full maps in memory.
- Print overlap is counted in whole cells.

## License

Apache-2.0. See `LICENSE` and `NOTICE`.
