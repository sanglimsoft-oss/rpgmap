import 'package:rpgmap_core/rpgmap_core.dart';
import 'package:test/test.dart';

void main() {
  test('cells per page', () {
    // A4 with 10 mm margins: 190 / 25.4 = 7.48, 277 / 25.4 = 10.9.
    final a4 = PrintSettings();
    expect((a4.cellsAcross, a4.cellsDown), (7, 10));
    // Letter with 0.25 in margins fits exactly 8 cells across.
    final letter = PrintSettings(paper: PaperSize.letter, marginMm: 6.35);
    expect((letter.cellsAcross, letter.cellsDown), (8, 10));
    final wide = a4.copyWith(landscape: true);
    expect((wide.cellsAcross, wide.cellsDown), (10, 7));
  });

  test('pages with overlap', () {
    // Across: origins 0, 6, 12, 18. Down: origins 0, 9.
    final pages = PrintSettings(overlap: 1).paginate(20, 15);
    expect(pages, hasLength(8));
    expect([for (final p in pages.take(4)) p.cells.left], [0, 6, 12, 18]);
    expect(pages.first.label, 'A1');
    expect(pages.last.label, 'B4');
    expect(pages.last.cells, GridRect(18, 9, 2, 6));
    expect(PrintSettings().paginate(7, 10), hasLength(1));
    expect(PrintSettings().paginate(8, 10), hasLength(2));
  });

  test('labels continue past Z', () {
    expect(pageLabel(25, 0), 'Z1');
    expect(pageLabel(26, 1), 'AA2');
    expect(() => pageLabel(-1, 0), throwsArgumentError);
  });

  test('invalid settings and JSON', () {
    expect(() => PrintSettings(marginMm: 100), throwsArgumentError);
    expect(() => PrintSettings(marginMm: double.nan), throwsArgumentError);
    expect(() => PrintSettings(overlap: 7), throwsArgumentError);
    expect(() => PrintSettings().paginate(0, 1), throwsArgumentError);
    final settings = PrintSettings(paper: PaperSize.letter, overlap: 2);
    final json = settings.toJson();
    expect(PrintSettings.fromJson(json).toJson(), json);
    expect(
        () => PrintSettings.fromJson(<String, Object?>{...json, 'paper': 'a0'}),
        throwsFormatException);
    expect(
        () =>
            PrintSettings.fromJson(<String, Object?>{...json, 'marginMm': 500}),
        throwsFormatException);
  });
}
