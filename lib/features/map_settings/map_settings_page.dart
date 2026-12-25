import 'package:flutter/material.dart';
import 'package:rpgmap_core/rpgmap_core.dart';

import '../../core/l10n.dart';
import '../../data/map_document.dart';

/// Largest side offered in the app; keeps export and drawing responsive.
const maxMapSide = 200;

typedef MapSettings = ({
  String name,
  int width,
  int height,
  ResizeAnchor anchor,
  bool showGrid,
  bool showNumbers,
});

String? sideError(BuildContext context, String? text) {
  final value = int.tryParse(text ?? '');
  return value == null || value < 1 || value > maxMapSide
      ? context.tr('1 to $maxMapSide', '1~$maxMapSide')
      : null;
}

class MapSettingsPage extends StatefulWidget {
  const MapSettingsPage({super.key, required this.document});

  final MapDocument document;

  @override
  State<MapSettingsPage> createState() => _MapSettingsPageState();
}

class _MapSettingsPageState extends State<MapSettingsPage> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.document.name);
  late final _width = TextEditingController(
    text: '${widget.document.map.width}',
  );
  late final _height = TextEditingController(
    text: '${widget.document.map.height}',
  );
  ResizeAnchor _anchor = ResizeAnchor.center;
  late bool _grid = widget.document.showGrid;
  late bool _numbers = widget.document.showNumbers;

  @override
  void dispose() {
    _name.dispose();
    _width.dispose();
    _height.dispose();
    super.dispose();
  }

  int? get _newWidth => int.tryParse(_width.text);
  int? get _newHeight => int.tryParse(_height.text);

  ResizeLoss? get _loss {
    final w = _newWidth, h = _newHeight;
    if (w == null || h == null) return null;
    if (w < 1 || h < 1 || w > maxMapSide || h > maxMapSide) return null;
    return previewResize(widget.document.map, w, h, _anchor);
  }

  Future<void> _apply() async {
    if (!_form.currentState!.validate()) return;
    final loss = _loss!;
    if (loss.tiles > 0 || loss.fogged > 0) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(context.tr('Cut off content?', '잘려 나갑니다')),
          content: Text(
            context.tr(
              '${loss.tiles} tiles and ${loss.fogged} fogged cells will be '
                  'removed. You can undo this in the editor.',
              '타일 ${loss.tiles}개와 안개 ${loss.fogged}칸이 사라집니다. '
                  '편집 화면에서 되돌릴 수 있습니다.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(context.tr('Cancel', '취소')),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(context.tr('Resize', '크기 변경')),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    if (!mounted) return;
    final name = _name.text.trim();
    Navigator.of(context).pop((
      name: name.isEmpty ? widget.document.name : name,
      width: _newWidth!,
      height: _newHeight!,
      anchor: _anchor,
      showGrid: _grid,
      showNumbers: _numbers,
    ));
  }

  Widget _side(TextEditingController controller, String label) => Expanded(
    child: TextFormField(
      controller: controller,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: label),
      validator: (text) => sideError(context, text),
      onChanged: (_) => setState(() {}),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final loss = _loss;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Map settings', '지도 설정'))),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                controller: _name,
                maxLength: 60,
                decoration: InputDecoration(
                  labelText: context.tr('Name', '이름'),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _side(_width, context.tr('Width (cells)', '가로(칸)')),
                  const SizedBox(width: 16),
                  _side(_height, context.tr('Height (cells)', '세로(칸)')),
                ],
              ),
              const SizedBox(height: 16),
              Text(context.tr('Keep in place when resizing', '크기 변경 때 고정할 위치')),
              const SizedBox(height: 8),
              SizedBox(
                width: 156,
                child: Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (final anchor in ResizeAnchor.values)
                      IconButton.outlined(
                        key: ValueKey(anchor),
                        tooltip: anchor.name,
                        isSelected: _anchor == anchor,
                        icon: const Icon(Icons.circle_outlined, size: 14),
                        selectedIcon: const Icon(Icons.circle, size: 14),
                        onPressed: () => setState(() => _anchor = anchor),
                      ),
                  ],
                ),
              ),
              if (loss != null && (loss.tiles > 0 || loss.fogged > 0))
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    context.tr(
                      'Will remove ${loss.tiles} tiles and ${loss.fogged} '
                          'fogged cells.',
                      '타일 ${loss.tiles}개와 안개 ${loss.fogged}칸이 잘립니다.',
                    ),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(context.tr('Grid lines', '격자선')),
                value: _grid,
                onChanged: (value) => setState(() => _grid = value),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(context.tr('Cell numbers', '칸 번호')),
                subtitle: Text(
                  context.tr('Visible when zoomed in', '확대하면 보입니다'),
                ),
                value: _numbers,
                onChanged: (value) => setState(() => _numbers = value),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _apply,
                  child: Text(context.tr('Apply', '적용')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
