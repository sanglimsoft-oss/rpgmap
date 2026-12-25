import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rpgmap_core/rpgmap_core.dart';

import '../../core/l10n.dart';
import '../../data/map_document.dart';
import '../../data/map_store.dart';
import '../../providers.dart';
import '../../tiles/tile_library.dart';

const _maxTiles = 256;

typedef ImportOptions = ({MapLayer layer, bool sheet, int tile, int spacing});

/// Picks PNG files and adds them, whole or cut into a grid, to "My tiles".
Future<void> importTiles(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  // Taken up front: the editor may be closed while the images are processed.
  final container = ProviderScope.containerOf(context, listen: false);
  final store = ref.read(storeProvider);
  final failed = context.tr('Could not import that image.', '이미지를 가져오지 못했습니다.');
  final none = context.tr(
    'No tiles of that size fit in the image.',
    '이미지에서 그 크기의 타일이 나오지 않습니다.',
  );
  try {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['png'],
    );
    if (files.isEmpty || !context.mounted) return;
    final options = await showDialog<ImportOptions>(
      context: context,
      builder: (_) => const ImportDialog(),
    );
    if (options == null) return;
    final added = <CustomTile>[];
    final stamp = newId();
    for (final file in files) {
      if (added.length >= _maxTiles) break;
      final image = await decodeImage(await file.xFile.readAsBytes());
      try {
        final slices = options.sheet
            ? sliceGrid(
                imageWidth: image.width,
                imageHeight: image.height,
                tileWidth: options.tile,
                tileHeight: options.tile,
                spacing: options.spacing,
              )
            : [
                (
                  column: 0,
                  row: 0,
                  left: 0,
                  top: 0,
                  width: image.width,
                  height: image.height,
                ),
              ];
        for (final slice in slices) {
          if (added.length >= _maxTiles) break;
          final id = 'c.$stamp.${added.length}';
          final base = file.name.replaceAll(RegExp(r'\.png$'), '');
          added.add((
            tile: TileDefinition(
              id: id,
              name: options.sheet ? '$base ${added.length + 1}' : base,
              layer: options.layer,
              image: '$id.png',
            ),
            png: await _cut(image, slice),
          ));
        }
      } finally {
        image.dispose();
      }
    }
    if (added.isEmpty) {
      messenger.showSnackBar(SnackBar(content: Text(none)));
      return;
    }
    await store.addTiles(added);
    container.invalidate(libraryProvider);
  } on Exception {
    messenger.showSnackBar(SnackBar(content: Text(failed)));
  } on ArgumentError {
    messenger.showSnackBar(SnackBar(content: Text(none)));
  }
}

Future<Uint8List> _cut(ui.Image image, TileSlice slice) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawImageRect(
    image,
    Rect.fromLTWH(
      slice.left.toDouble(),
      slice.top.toDouble(),
      slice.width.toDouble(),
      slice.height.toDouble(),
    ),
    Rect.fromLTWH(0, 0, tilePixels.toDouble(), tilePixels.toDouble()),
    Paint()..filterQuality = FilterQuality.medium,
  );
  final picture = recorder.endRecording();
  final tile = await picture.toImage(tilePixels, tilePixels);
  picture.dispose();
  final data = await tile.toByteData(format: ui.ImageByteFormat.png);
  tile.dispose();
  return data!.buffer.asUint8List();
}

class ImportDialog extends StatefulWidget {
  const ImportDialog({super.key});

  @override
  State<ImportDialog> createState() => _ImportDialogState();
}

class _ImportDialogState extends State<ImportDialog> {
  final _form = GlobalKey<FormState>();
  final _tile = TextEditingController(text: '64');
  final _spacing = TextEditingController(text: '0');
  MapLayer _layer = MapLayer.floor;
  bool _sheet = false;

  @override
  void dispose() {
    _tile.dispose();
    _spacing.dispose();
    super.dispose();
  }

  Widget _number(TextEditingController controller, String label, int min) =>
      TextFormField(
        controller: controller,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(labelText: label),
        validator: (text) {
          final value = int.tryParse(text ?? '');
          return value == null || value < min || value > 4096
              ? context.tr('Enter a whole number', '숫자를 입력하세요')
              : null;
        },
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.tr('Import tiles', '타일 가져오기')),
    scrollable: true,
    content: Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.tr('Layer', '레이어')),
          Wrap(
            spacing: 8,
            children: [
              for (final (layer, label) in [
                (MapLayer.floor, context.tr('Floor', '바닥')),
                (MapLayer.structure, context.tr('Walls', '벽')),
                (MapLayer.prop, context.tr('Props', '소품')),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: _layer == layer,
                  onSelected: (_) => setState(() => _layer = layer),
                ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(context.tr('Cut a tile sheet', '타일 시트 자르기')),
            value: _sheet,
            onChanged: (value) => setState(() => _sheet = value),
          ),
          if (_sheet) ...[
            _number(_tile, context.tr('Tile size (px)', '타일 크기(px)'), 1),
            _number(_spacing, context.tr('Gap (px)', '간격(px)'), 0),
          ],
          const SizedBox(height: 8),
          Text(
            context.tr(
              'Use only images you have the right to use.',
              '사용할 권리가 있는 이미지만 가져오세요.',
            ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(context.tr('Cancel', '취소')),
      ),
      FilledButton(
        onPressed: () {
          if (!_form.currentState!.validate()) return;
          Navigator.of(context).pop((
            layer: _layer,
            sheet: _sheet,
            tile: int.tryParse(_tile.text) ?? 64,
            spacing: int.tryParse(_spacing.text) ?? 0,
          ));
        },
        child: Text(context.tr('Import', '가져오기')),
      ),
    ],
  );
}
