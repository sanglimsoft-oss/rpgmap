import 'map.dart';

/// One undoable step, stored as the entries that changed.
final class MapEdit {
  MapEdit._(this._cells, this._fog, this._snapshots);

  /// Records the difference between two states of a map.
  ///
  /// A size change cannot be expressed per cell, so both maps are kept then.
  factory MapEdit.between(TileMap before, TileMap after) {
    if (before.width != after.width || before.height != after.height) {
      return MapEdit._(const [], const [], (before: before, after: after));
    }
    final cells = <_CellDiff>[];
    for (final layer in MapLayer.values) {
      final a = before.layer(layer), b = after.layer(layer);
      for (var i = 0; i < a.length; i++) {
        if (a[i] != b[i]) {
          cells.add((layer: layer, index: i, before: a[i], after: b[i]));
        }
      }
    }
    final fog = [
      for (var i = 0; i < before.fog.length; i++)
        if (before.fog[i] != after.fog[i]) i,
    ];
    return MapEdit._(cells, fog, null);
  }

  final List<_CellDiff> _cells;
  final List<int> _fog;
  final ({TileMap before, TileMap after})? _snapshots;

  /// Whether the two states were identical.
  bool get isEmpty => _snapshots == null && _cells.isEmpty && _fog.isEmpty;

  TileMap _apply(TileMap map, {required bool forward}) {
    final snapshots = _snapshots;
    if (snapshots != null) {
      return forward ? snapshots.after : snapshots.before;
    }
    final layers = <MapLayer, List<Cell?>>{};
    for (final diff in _cells) {
      final list = layers.putIfAbsent(
          diff.layer, () => List<Cell?>.of(map.layer(diff.layer)));
      list[diff.index] = forward ? diff.after : diff.before;
    }
    final fog = List<bool>.of(map.fog);
    for (final index in _fog) {
      fog[index] = !fog[index];
    }
    return map.copyWith(layers: layers, fog: fog);
  }
}

typedef _CellDiff = ({MapLayer layer, int index, Cell? before, Cell? after});

/// The result of an undo or redo: the new history and the restored map.
typedef HistoryStep = ({History history, TileMap map});

/// Immutable undo and redo stacks.
final class History {
  /// Creates an empty history keeping at most [limit] steps.
  History({this.limit = 50})
      : _done = const [],
        _undone = const [] {
    if (limit < 1) {
      throw ArgumentError.value(limit, 'limit', 'must be positive');
    }
    throw ArgumentError.value(limit, 'limit', 'must be positive');
  }

  History._(this.limit, this._done, this._undone);

  /// Maximum number of undoable steps.
  final int limit;

  final List<MapEdit> _done;
  final List<MapEdit> _undone;

  /// Steps available to [undo].
  int get undoCount => _done.length;

  /// Steps available to [redo].
  int get redoCount => _undone.length;

  /// Adds one step; record a whole drag as a single step.
  ///
  /// Unchanged maps are ignored. A new step discards the redo stack.
  History record(TileMap before, TileMap after) {
    final edit = MapEdit.between(before, after);
    if (edit.isEmpty) return this;
    final done = [..._done, edit];
    if (done.length > limit) done.removeAt(0);
    return History._(limit, done, const []);
  }

  /// Reverts the latest step of [map], or returns `null` if there is none.
  HistoryStep? undo(TileMap map) {
    if (_done.isEmpty) return null;
    final edit = _done.last;
    return (
      history: History._(
          limit, _done.sublist(0, _done.length - 1), [..._undone, edit]),
      map: edit._apply(map, forward: false),
    );
  }

  /// Reapplies the latest undone step, or returns `null` if there is none.
  HistoryStep? redo(TileMap map) {
    if (_undone.isEmpty) return null;
    final edit = _undone.last;
    return (
      history: History._(
          limit, [..._done, edit], _undone.sublist(0, _undone.length - 1)),
      map: edit._apply(map, forward: true),
    );
  }
}
