import 'package:flutter/foundation.dart';
import 'package:rpgmap_core/rpgmap_core.dart';

import '../../data/map_document.dart';

enum EditTool {
  brush,
  eraser,
  rect,
  fill,
  picker,
  select,
  paste,
  fogHide,
  fogReveal,
  pan,
}

/// Editing state of one open map.
class EditorController extends ChangeNotifier {
  EditorController(this._document);

  MapDocument _document;
  History _history = History();

  EditTool _tool = EditTool.brush;
  MapLayer _layer = MapLayer.floor;
  int _size = 1;
  Cell _stamp = Cell('d.floor.gray');

  TileMap? _before;
  final List<GridPoint> _path = [];

  GridRect? _marked;
  MapClip? _clip;

  /// Raised on every change that needs saving.
  int revision = 0;

  MapDocument get document => _document;
  TileMap get map => _document.map;
  EditTool get tool => _tool;
  MapLayer get layer => _layer;
  int get size => _size;
  Cell get stamp => _stamp;
  bool get canUndo => _history.undoCount > 0;
  bool get canRedo => _history.redoCount > 0;

  /// Rectangle being dragged out, or the area marked for copying.
  GridRect? get selection =>
      (_tool == EditTool.rect || _tool == EditTool.select) && _path.isNotEmpty
      ? GridRect.fromCorners(_path.first, _path.last)
      : _tool == EditTool.select
      ? _marked
      : null;

  bool get canCopy => _tool == EditTool.select && _marked != null;
  bool get canPaste => _clip != null;

  /// Copies every layer of the marked area and switches to pasting.
  void copy() {
    final area = _marked;
    if (area == null) return;
    _clip = MapClip.copy(map, area);
    tool = EditTool.paste;
  }

  set tool(EditTool value) {
    if (value == EditTool.paste && _clip == null) return;
    _tool = value;
    _marked = null;
    notifyListeners();
  }

  set layer(MapLayer value) {
    _layer = value;
    notifyListeners();
  }

  set size(int value) {
    _size = value.clamp(1, 5);
    notifyListeners();
  }

  void selectTile(String id, MapLayer layer) {
    _stamp = _stamp.copyWith(tile: id);
    _layer = layer;
    if (_tool != EditTool.rect && _tool != EditTool.fill) {
      _tool = EditTool.brush;
    }
    notifyListeners();
  }

  /// Stops painting with a tile that no longer exists.
  void forgetTile(String id) {
    if (_stamp.tile != id) return;
    _stamp = _stamp.copyWith(tile: 'd.floor.gray');
    _layer = MapLayer.floor;
    notifyListeners();
  }

  void rotate() {
    _stamp = _stamp.copyWith(turns: (_stamp.turns + 1) % 4);
    notifyListeners();
  }

  void flipHorizontal() {
    _stamp = _stamp.copyWith(flipX: !_stamp.flipX);
    notifyListeners();
  }

  void flipVertical() {
    _stamp = _stamp.copyWith(flipY: !_stamp.flipY);
    notifyListeners();
  }

  GridPoint _clamp(GridPoint p) =>
      GridPoint(p.x.clamp(0, map.width - 1), p.y.clamp(0, map.height - 1));

  void startStroke(GridPoint point) {
    if (_tool == EditTool.pan) return;
    _before = map;
    _path.clear();
    _extend(point);
  }

  void moveStroke(GridPoint point) {
    if (_before == null) return;
    if (_path.isNotEmpty && _path.last == point) return;
    _extend(point);
  }

  void _extend(GridPoint point) {
    switch (_tool) {
      case EditTool.brush || EditTool.eraser:
      case EditTool.fogHide || EditTool.fogReveal:
        // Only the newest segment is stamped; earlier cells are already set.
        final segment = [if (_path.isNotEmpty) _path.last, point];
        _path.add(point);
        _setMap(switch (_tool) {
          EditTool.brush => paint(map, _layer, segment, _stamp, size: _size),
          EditTool.eraser => erase(map, _layer, segment, size: _size),
          _ => paintFog(
            map,
            segment,
            hidden: _tool == EditTool.fogHide,
            size: _size,
          ),
        });
      case EditTool.rect || EditTool.select:
        if (_path.isEmpty && !map.contains(point)) {
          _before = null;
          return;
        }
        _path.add(_clamp(point));
        notifyListeners();
      case EditTool.fill || EditTool.picker || EditTool.paste:
        if (_path.isEmpty) _path.add(point);
      case EditTool.pan:
        break;
    }
  }

  void endStroke() {
    final before = _before;
    if (before == null) return;
    _before = null;
    if (_path.isNotEmpty) {
      final first = _path.first;
      switch (_tool) {
        case EditTool.rect:
          _setMap(fillRect(map, _layer, selection!, _stamp));
        case EditTool.select:
          _marked = selection;
        case EditTool.paste when map.contains(first):
          _setMap(_clip!.paste(map, first));
        case EditTool.fill when map.contains(first):
          _setMap(floodFill(map, _layer, first, _stamp));
        case EditTool.picker when map.contains(first):
          final picked = pickCell(map, first);
          if (picked != null) {
            _stamp = picked.cell;
            _layer = picked.layer;
            _tool = EditTool.brush;
          }
        default:
          break;
      }
    }
    _path.clear();
    _history = _history.record(before, map);
    notifyListeners();
  }

  /// Drops the stroke in progress, as when a second finger lands.
  void cancelStroke() {
    final before = _before;
    if (before == null) return;
    _before = null;
    _path.clear();
    _setMap(before);
    notifyListeners();
  }

  void _setMap(TileMap next) {
    if (identical(next, map)) return;
    // A marked area may fall outside a map of another size.
    if (next.width != map.width || next.height != map.height) _marked = null;
    _document = _document.copyWith(map: next, updated: DateTime.now());
    revision++;
    notifyListeners();
  }

  /// Applies a whole-map change as one undo step.
  void replaceMap(TileMap next) {
    final before = map;
    _setMap(next);
    _history = _history.record(before, next);
    notifyListeners();
  }

  void updateDocument({String? name, bool? showGrid, bool? showNumbers}) {
    _document = _document.copyWith(
      name: name,
      showGrid: showGrid,
      showNumbers: showNumbers,
      updated: DateTime.now(),
    );
    revision++;
    notifyListeners();
  }

  void undo() => _step(_history.undo(map));

  void redo() => _step(_history.redo(map));

  void _step(HistoryStep? step) {
    if (step == null) return;
    _history = step.history;
    _setMap(step.map);
    notifyListeners();
  }
}
