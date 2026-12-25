import 'dart:math' as math;

import 'geometry.dart';
import 'json.dart';

/// Supported paper sizes in portrait orientation.
enum PaperSize {
  /// ISO A4, 210 x 297 mm.
  a4(210, 297),

  /// US Letter, 8.5 x 11 in.
  letter(215.9, 279.4);

  const PaperSize(this.widthMm, this.heightMm);

  /// Short edge in millimetres.
  final double widthMm;

  /// Long edge in millimetres.
  final double heightMm;
}

/// One printed sheet.
typedef PrintPage = ({String label, int row, int column, GridRect cells});

/// Settings for printing at 1 cell = 1 inch.
final class PrintSettings {
  /// Creates settings; [overlap] is the number of cells repeated between pages.
  PrintSettings({
    this.paper = PaperSize.a4,
    this.landscape = false,
    this.marginMm = 10,
    this.overlap = 0,
  }) {
    if (!(marginMm >= 0 && marginMm.isFinite)) {
      throw ArgumentError.value(marginMm, 'marginMm', 'must not be negative');
    }
    if (overlap < 0) {
      throw ArgumentError.value(overlap, 'overlap', 'must not be negative');
    }
    if (overlap >= cellsAcross || overlap >= cellsDown) {
      throw ArgumentError('The page has no room for new cells');
    }
  }

  /// Reads the output of [toJson].
  factory PrintSettings.fromJson(Object? source) {
    final json = asObject(source, 'print settings');
    checkVersion(json);
    final paper = PaperSize.values.asNameMap()[json['paper']];
    final margin = json['marginMm'];
    if (paper == null || margin is! num) {
      throw const FormatException('Invalid paper or margin');
    }
    try {
      return PrintSettings(
        paper: paper,
        landscape: asFlag(json['landscape'], 'landscape'),
        marginMm: margin.toDouble(),
        overlap: asInt(json['overlap'], 'overlap', min: 0, max: 100),
      );
    } on ArgumentError catch (error) {
      throw FormatException('Invalid print settings: ${error.message}');
    }
  }

  /// Millimetres in one cell.
  static const cellMm = 25.4;

  /// Paper size.
  final PaperSize paper;

  /// Whether the long edge is horizontal.
  final bool landscape;

  /// Unprinted border on every side.
  final double marginMm;

  /// Cells shared by neighbouring pages.
  final int overlap;

  /// Whole cells that fit across one page.
  int get cellsAcross => _fit(landscape ? paper.heightMm : paper.widthMm);

  /// Whole cells that fit down one page.
  int get cellsDown => _fit(landscape ? paper.widthMm : paper.heightMm);

  // The tolerance keeps an exact fit from being lost to rounding.
  int _fit(double edge) =>
      math.max(0, ((edge - 2 * marginMm) / cellMm + 1e-9).floor());

  /// Returns a copy with the given fields replaced.
  PrintSettings copyWith({
    PaperSize? paper,
    bool? landscape,
    double? marginMm,
    int? overlap,
  }) =>
      PrintSettings(
        paper: paper ?? this.paper,
        landscape: landscape ?? this.landscape,
        marginMm: marginMm ?? this.marginMm,
        overlap: overlap ?? this.overlap,
      );

  /// JSON form.
  Map<String, Object?> toJson() => {
        'version': 1,
        'paper': paper.name,
        'landscape': landscape,
        'marginMm': marginMm,
        'overlap': overlap,
      };

  /// Splits a `width` by `height` map into pages, row by row.
  List<PrintPage> paginate(int width, int height) {
    if (width < 1 || height < 1) {
      throw ArgumentError('Map size must be positive');
    }
    int pages(int length, int per) => length <= per
        ? 1
        : 1 + (length - per + per - overlap - 1) ~/ (per - overlap);
    final across = cellsAcross, down = cellsDown;
    return [
      for (var row = 0; row < pages(height, down); row++)
        for (var column = 0; column < pages(width, across); column++)
          (
            label: pageLabel(row, column),
            row: row,
            column: column,
            cells: GridRect(column * (across - overlap), row * (down - overlap),
                    across, down)
                .clip(width, height),
          ),
    ];
  }
}

/// Sheet label such as `A1`: letters for the row, a number for the column.
String pageLabel(int row, int column) {
  if (row < 0 || column < 0) throw ArgumentError('Indexes start at 0');
  var letters = '';
  for (var n = row; n >= 0; n = n ~/ 26 - 1) {
    letters = String.fromCharCode(65 + n % 26) + letters;
  }
  return '$letters${column + 1}';
}
