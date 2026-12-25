import 'dart:isolate';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:rpgmap_core/rpgmap_core.dart';

import '../../render/map_renderer.dart';
import '../../tiles/tile_library.dart';

const maxPdfPages = 100;

typedef Drawing = ({bool grid, bool numbers, FogView fog});

/// Lowers the requested pixels per cell until the bitmap stays manageable.
int safeCellPixels(TileMap map, int wanted) {
  final bySide = 8192 ~/ math.max(map.width, map.height);
  final byArea = math.sqrt(24e6 / (map.width * map.height)).floor();
  return math.max(1, math.min(wanted, math.min(bySide, byArea)));
}

Future<Uint8List> exportPng(
  TileMap map,
  TileLibrary library, {
  required int cell,
  required Drawing drawing,
}) async {
  final image = await renderMapImage(
    map,
    library,
    cell: safeCellPixels(map, cell),
    area: GridRect(0, 0, map.width, map.height),
    grid: drawing.grid,
    numbers: drawing.numbers,
    fog: drawing.fog,
  );
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}

/// A printed sheet; lengths are in PDF points (72 per inch).
typedef SheetData = ({
  String? label,
  double pageWidth,
  double pageHeight,
  double left,
  double top,
  double width,
  double height,
  Uint8List rgba,
  int pixelWidth,
  int pixelHeight,
});

Future<SheetData> _sheet(
  TileMap map,
  TileLibrary library,
  Drawing drawing, {
  required GridRect cells,
  required int pixels,
  required String? label,
  required double pageWidth,
  required double pageHeight,
  required double margin,
  required double cellPoints,
}) async {
  final image = await renderMapImage(
    map,
    library,
    cell: pixels,
    area: cells,
    grid: drawing.grid,
    numbers: drawing.numbers,
    fog: drawing.fog,
  );
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    return (
      label: label,
      pageWidth: pageWidth,
      pageHeight: pageHeight,
      left: margin,
      top: margin,
      width: cells.width * cellPoints,
      height: cells.height * cellPoints,
      rgba: data!.buffer.asUint8List(),
      pixelWidth: image.width,
      pixelHeight: image.height,
    );
  } finally {
    image.dispose();
  }
}

/// Pages at exactly 1 cell = 1 inch. Print at 100% ("actual size").
Future<Uint8List> exportPrintPdf(
  TileMap map,
  TileLibrary library, {
  required PrintSettings settings,
  required Drawing drawing,
  required int dpi,
}) async {
  final pages = settings.paginate(map.width, map.height);
  if (pages.length > maxPdfPages) {
    throw StateError('Too many pages: ${pages.length}');
  }
  // Keeps the raw page bitmaps together under about 300 MB.
  final perPage = settings.cellsAcross * settings.cellsDown;
  final limit = math.sqrt(75e6 / (pages.length * perPage)).floor();
  final pixels = math.max(36, math.min(dpi, limit));
  final portrait = (settings.paper.widthMm, settings.paper.heightMm);
  final (widthMm, heightMm) = settings.landscape
      ? (portrait.$2, portrait.$1)
      : portrait;
  final sheets = <SheetData>[];
  for (final page in pages) {
    sheets.add(
      await _sheet(
        map,
        library,
        drawing,
        cells: page.cells,
        pixels: pixels,
        label: '${page.label}   1 cell = 1 inch',
        pageWidth: widthMm * PdfPageFormat.mm,
        pageHeight: heightMm * PdfPageFormat.mm,
        margin: settings.marginMm * PdfPageFormat.mm,
        cellPoints: PdfPageFormat.inch,
      ),
    );
  }
  return _buildInIsolate(sheets);
}

/// The whole map scaled to fit a single page.
Future<Uint8List> exportFitPdf(
  TileMap map,
  TileLibrary library, {
  required PaperSize paper,
  required Drawing drawing,
}) async {
  final landscape = map.width > map.height;
  final width = (landscape ? paper.heightMm : paper.widthMm) * PdfPageFormat.mm;
  final height =
      (landscape ? paper.widthMm : paper.heightMm) * PdfPageFormat.mm;
  const margin = 10 * PdfPageFormat.mm;
  final cellPoints = math.min(
    (width - 2 * margin) / map.width,
    (height - 2 * margin) / map.height,
  );
  final sheet = await _sheet(
    map,
    library,
    drawing,
    cells: GridRect(0, 0, map.width, map.height),
    pixels: safeCellPixels(map, math.max(8, (cellPoints * 200 / 72).round())),
    label: null,
    pageWidth: width,
    pageHeight: height,
    margin: margin,
    cellPoints: cellPoints,
  );
  return _buildInIsolate([sheet]);
}

Future<Uint8List> _buildInIsolate(List<SheetData> sheets) =>
    Isolate.run(() => buildPdf(sheets));

/// Assembles the document; pure Dart so it can run off the UI thread.
Future<Uint8List> buildPdf(List<SheetData> sheets) {
  final document = pw.Document();
  for (final sheet in sheets) {
    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat(sheet.pageWidth, sheet.pageHeight),
        margin: pw.EdgeInsets.zero,
        build: (_) => pw.Stack(
          children: [
            pw.SizedBox(width: sheet.pageWidth, height: sheet.pageHeight),
            pw.Positioned(
              left: sheet.left,
              top: sheet.top,
              child: pw.Image(
                pw.RawImage(
                  bytes: sheet.rgba,
                  width: sheet.pixelWidth,
                  height: sheet.pixelHeight,
                ),
                width: sheet.width,
                height: sheet.height,
                fit: pw.BoxFit.fill,
              ),
            ),
            if (sheet.label != null)
              pw.Positioned(
                left: sheet.left,
                top: 8,
                child: pw.Text(
                  sheet.label!,
                  style: const pw.TextStyle(fontSize: 9),
                ),
              ),
          ],
        ),
      ),
    );
  }
  return document.save();
}
