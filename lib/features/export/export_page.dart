import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:sanglimsoft_design/sanglimsoft_design.dart';
import 'package:path_provider/path_provider.dart';
import 'package:rpgmap_core/rpgmap_core.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n.dart';
import '../../data/map_document.dart';
import '../../render/map_renderer.dart';
import '../../tiles/tile_library.dart';
import 'export_service.dart';

enum _Format { png, printPdf, fitPdf }

String exportFileName(String name, String extension) {
  final cleaned = name.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '_').trim();
  // Duplicates keep growing the name; file systems stop at 255 bytes.
  final safe = String.fromCharCodes(cleaned.runes.take(60)).trim();
  return '${safe.isEmpty || safe.startsWith('.') ? 'map' : safe}.$extension';
}

class ExportPage extends StatefulWidget {
  const ExportPage({super.key, required this.document, required this.library});

  final MapDocument document;
  final TileLibrary library;

  @override
  State<ExportPage> createState() => _ExportPageState();
}

class _ExportPageState extends State<ExportPage> {
  _Format _format = _Format.png;
  int _cell = 64;
  PaperSize _paper = PaperSize.a4;
  bool _landscape = false;
  bool _overlap = false;
  bool _sharp = false;
  late bool _grid = widget.document.showGrid;
  late bool _numbers = widget.document.showNumbers;
  FogView _fog = FogView.hidden;
  bool _busy = false;

  TileMap get _map => widget.document.map;

  PrintSettings get _print => PrintSettings(
    paper: _paper,
    landscape: _landscape,
    overlap: _overlap ? 1 : 0,
  );

  Future<void> _export({required bool share}) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.tr('Export failed.', '내보내지 못했습니다.');
    final saved = context.tr('Saved.', '저장했습니다.');
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    setState(() => _busy = true);
    try {
      final drawing = (grid: _grid, numbers: _numbers, fog: _fog);
      final Uint8List bytes = switch (_format) {
        _Format.png => await exportPng(
          _map,
          widget.library,
          cell: _cell,
          drawing: drawing,
        ),
        _Format.printPdf => await exportPrintPdf(
          _map,
          widget.library,
          settings: _print,
          drawing: drawing,
          dpi: _sharp ? 200 : 120,
        ),
        _Format.fitPdf => await exportFitPdf(
          _map,
          widget.library,
          paper: _paper,
          drawing: drawing,
        ),
      };
      final png = _format == _Format.png;
      final name = exportFileName(widget.document.name, png ? 'png' : 'pdf');
      final type = png ? 'image/png' : 'application/pdf';
      if (share) {
        final folder = await getTemporaryDirectory();
        final file = await File('${folder.path}/$name').writeAsBytes(bytes);
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(file.path, mimeType: type)],
            sharePositionOrigin: origin,
          ),
        );
      } else {
        final uri = await FilePicker.saveFile(
          fileName: name,
          bytes: bytes,
          mimeType: type,
        );
        if (uri != null) {
          messenger.showSnackBar(SnackBar(content: Text(saved)));
        }
      }
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    } on Error catch (error) {
      debugPrint('Export failed: $error');
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _choices<T>(
    String title,
    List<(T, String)> items,
    T value,
    void Function(T) onSelected,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleSmall),
        Wrap(
          spacing: 8,
          children: [
            for (final (item, label) in items)
              ChoiceChip(
                label: Text(label),
                selected: item == value,
                onSelected: (_) => setState(() => onSelected(item)),
              ),
          ],
        ),
      ],
    ),
  );

  Widget _switch(String title, bool value, void Function(bool) onChanged) =>
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(title),
        value: value,
        onChanged: (v) => setState(() => onChanged(v)),
      );

  @override
  Widget build(BuildContext context) {
    final pages = _format == _Format.printPdf
        ? _print.paginate(_map.width, _map.height).length
        : 1;
    final tooMany = pages > maxPdfPages;
    final pixels = safeCellPixels(_map, _cell);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Export', '내보내기'))),
      bottomNavigationBar: ActionDock(
        action: ActionDot(
          icon: Icons.ios_share,
          tooltip: context.tr('Share', '공유'),
          onPressed: _busy || tooMany ? null : () => _export(share: true),
        ),
        title: context.tr('Share', '공유'),
        onTap: _busy || tooMany ? null : () => _export(share: true),
        trailing: IconButton(
          tooltip: context.tr('Save to device', '기기에 저장'),
          icon: const Icon(Icons.save_alt),
          onPressed: _busy || tooMany ? null : () => _export(share: false),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _choices(
            context.tr('Format', '형식'),
            [
              (_Format.png, context.tr('PNG image', 'PNG 이미지')),
              (
                _Format.printPdf,
                context.tr('PDF, 1 cell = 1 inch', 'PDF, 1칸 = 1인치'),
              ),
              (_Format.fitPdf, context.tr('PDF, one page', 'PDF, 한 장')),
            ],
            _format,
            (v) => _format = v,
          ),
          if (_format == _Format.png) ...[
            _choices(
              context.tr('Pixels per cell', '칸당 픽셀'),
              [(32, '32'), (64, '64'), (128, '128')],
              _cell,
              (v) => _cell = v,
            ),
            Text(
              '${_map.width * pixels} × ${_map.height * pixels} px'
              '${pixels < _cell ? context.tr(' (reduced to fit)', ' (크기 제한으로 줄임)') : ''}',
            ),
            if (_numbers && pixels < minNumberCell)
              Text(
                context.tr(
                  'Cells are too small for numbers; they will be left out.',
                  '칸이 작아 칸 번호는 빠집니다.',
                ),
              ),
          ] else
            _choices(
              context.tr('Paper', '용지'),
              [(PaperSize.a4, 'A4'), (PaperSize.letter, 'Letter')],
              _paper,
              (v) => _paper = v,
            ),
          if (_format == _Format.printPdf) ...[
            _switch(
              context.tr('Landscape', '가로 방향'),
              _landscape,
              (v) => _landscape = v,
            ),
            _switch(
              context.tr('Overlap pages by 1 cell', '쪽 사이 1칸 겹치기'),
              _overlap,
              (v) => _overlap = v,
            ),
            _switch(
              context.tr('High resolution', '고해상도'),
              _sharp,
              (v) => _sharp = v,
            ),
            Text(
              tooMany
                  ? context.tr(
                      '$pages pages is over the limit of $maxPdfPages. '
                          'Export PNG or one page instead.',
                      '$pages쪽은 한도($maxPdfPages쪽)를 넘습니다. '
                          'PNG나 한 장 PDF를 쓰세요.',
                    )
                  : context.tr(
                      'Pages: $pages. Print at 100% (actual size).',
                      '$pages쪽. 인쇄할 때 배율 100%(실제 크기)를 고르세요.',
                    ),
            ),
          ],
          const Divider(height: 32),
          _switch(context.tr('Grid lines', '격자선'), _grid, (v) => _grid = v),
          _switch(
            context.tr('Cell numbers', '칸 번호'),
            _numbers,
            (v) => _numbers = v,
          ),
          _choices(
            context.tr('Fog', '안개'),
            [
              (FogView.hidden, context.tr('Hidden (players)', '가림(참가자용)')),
              (FogView.translucent, context.tr('Shaded (GM)', '비침(진행자용)')),
              (FogView.off, context.tr('Ignore', '없이')),
            ],
            _fog,
            (v) => _fog = v,
          ),
          if (_busy) const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}
