/// A cell position; `x` grows to the right and `y` grows downwards.
final class GridPoint {
  /// Creates a position.
  const GridPoint(this.x, this.y);

  /// Column index.
  final int x;

  /// Row index.
  final int y;

  @override
  bool operator ==(Object other) =>
      other is GridPoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => '($x, $y)';
}

/// A rectangle of whole cells.
final class GridRect {
  /// Creates a rectangle; a negative size is rejected.
  GridRect(this.left, this.top, this.width, this.height) {
    if (width < 0 || height < 0) {
      throw ArgumentError('Rectangle size must not be negative');
    }
  }

  /// Creates the rectangle that includes both corner cells, in any order.
  factory GridRect.fromCorners(GridPoint a, GridPoint b) => GridRect(
        a.x < b.x ? a.x : b.x,
        a.y < b.y ? a.y : b.y,
        (a.x - b.x).abs() + 1,
        (a.y - b.y).abs() + 1,
      );

  /// First column.
  final int left;

  /// First row.
  final int top;

  /// Number of columns.
  final int width;

  /// Number of rows.
  final int height;

  /// Column just past the rectangle.
  int get right => left + width;

  /// Row just past the rectangle.
  int get bottom => top + height;

  /// The part of this rectangle inside a `columns` by `rows` grid.
  GridRect clip(int columns, int rows) {
    final l = left.clamp(0, columns);
    final t = top.clamp(0, rows);
    return GridRect(
        l, t, right.clamp(l, columns) - l, bottom.clamp(t, rows) - t);
  }

  @override
  bool operator ==(Object other) =>
      other is GridRect &&
      other.left == left &&
      other.top == top &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(left, top, width, height);

  @override
  String toString() => 'GridRect($left, $top, $width, $height)';
}
