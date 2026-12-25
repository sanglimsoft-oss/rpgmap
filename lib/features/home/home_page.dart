import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sanglimsoft_design/sanglimsoft_design.dart';
import 'package:rpgmap_core/rpgmap_core.dart';

import '../../core/app_info.dart';
import '../../core/l10n.dart';
import '../../data/map_document.dart';
import '../../providers.dart';
import '../../render/map_renderer.dart';
import '../../tiles/tile_library.dart';
import '../editor/editor_page.dart';
import '../map_settings/map_settings_page.dart';
import '../settings/settings_page.dart';

/// The list of saved maps.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  Future<void> _open(BuildContext context, MapDocument document) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => EditorPage(document: document)),
      );

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final document = await showDialog<MapDocument>(
      context: context,
      builder: (_) => const NewMapDialog(),
    );
    if (document == null || !context.mounted) return;
    final maps = ref.read(mapsProvider.notifier);
    if (!await _store(context, () => maps.save(document))) return;
    if (context.mounted) await _open(context, document);
  }

  /// Runs a change to the saved maps and reports a failure.
  Future<bool> _store(
    BuildContext context,
    Future<void> Function() change,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.tr('Could not save the change.', '변경을 저장하지 못했습니다.');
    try {
      await change();
      return true;
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
      return false;
    }
  }

  Future<void> _action(
    BuildContext context,
    WidgetRef ref,
    String action,
    MapDocument document,
  ) async {
    final maps = ref.read(mapsProvider.notifier);
    if (action == 'copy') {
      final suffix = context.tr('copy', '사본');
      final copy = document.copyWith(
        id: newId(),
        name: '${document.name} $suffix',
        updated: DateTime.now(),
      );
      await _store(context, () => maps.save(copy));
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.tr('Delete this map?', '이 지도를 지울까요?')),
        content: Text(document.name),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.tr('Cancel', '취소')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(context.tr('Delete', '삭제')),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await _store(context, () => maps.delete(document.id));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final maps = ref.watch(mapsProvider);
    final library = ref.watch(libraryProvider).value;
    final date = MaterialLocalizations.of(context);
    final latest = maps.value?.firstOrNull;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          context.tr(AppInfo.nameEn, AppInfo.nameKo),
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: context.tr('Settings', '설정'),
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
            ),
          ),
        ],
      ),
      bottomNavigationBar: ActionDock(
        action: ActionDot(
          icon: Icons.add,
          tooltip: context.tr('New map', '새 지도'),
          onPressed: () => _create(context, ref),
        ),
        title: latest == null
            ? context.tr('New map', '새 지도')
            : context.tr('Continue', '이어 그리기'),
        caption: latest?.name,
        onTap: latest == null
            ? () => _create(context, ref)
            : () => _open(context, latest),
      ),
      body: maps.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: FilledButton.tonal(
            onPressed: () => ref.invalidate(mapsProvider),
            child: Text(context.tr('Could not load. Retry', '불러오지 못함. 다시 시도')),
          ),
        ),
        data: (documents) => documents.isEmpty
            ? Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(SlGap.xl),
                  child: Text(
                    context.tr(
                      'Draw dungeon and village maps, then print them at '
                          '1 cell = 1 inch.',
                      '던전과 마을 지도를 그리고 1칸 = 1인치로 인쇄하세요.',
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : GridView.builder(
                padding: const EdgeInsets.all(SlGap.m),
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 220,
                  mainAxisExtent:
                      124 + MediaQuery.textScalerOf(context).scale(40),
                  mainAxisSpacing: SlGap.s,
                  crossAxisSpacing: SlGap.s,
                ),
                itemCount: documents.length,
                itemBuilder: (context, index) {
                  final document = documents[index];
                  final theme = Theme.of(context);
                  return Material(
                    color: theme.colorScheme.surfaceContainer,
                    borderRadius: slCorners,
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _open(context, document),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.all(SlGap.s),
                                  child: library == null
                                      ? const Icon(Icons.map_outlined)
                                      : CustomPaint(
                                          painter: _Thumbnail(
                                            document.map,
                                            library,
                                          ),
                                        ),
                                ),
                                Positioned(
                                  top: SlGap.xs,
                                  right: SlGap.xs,
                                  child: Material(
                                    color: theme.colorScheme.surfaceContainer,
                                    shape: const CircleBorder(),
                                    child: PopupMenuButton<String>(
                                      onSelected: (value) => _action(
                                        context,
                                        ref,
                                        value,
                                        document,
                                      ),
                                      itemBuilder: (context) => [
                                        PopupMenuItem(
                                          value: 'copy',
                                          child: Text(
                                            context.tr('Duplicate', '복제'),
                                          ),
                                        ),
                                        PopupMenuItem(
                                          value: 'delete',
                                          child: Text(
                                            context.tr('Delete', '삭제'),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  document.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleSmall,
                                ),
                                Text(
                                  '${document.map.width} × '
                                  '${document.map.height} · '
                                  '${date.formatShortDate(document.updated)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _Thumbnail extends CustomPainter {
  const _Thumbnail(this.map, this.library);

  final TileMap map;
  final TileLibrary library;

  @override
  void paint(Canvas canvas, Size size) {
    final cell =
        size.shortestSide / (map.width > map.height ? map.width : map.height);
    canvas.translate(
      (size.width - map.width * cell) / 2,
      (size.height - map.height * cell) / 2,
    );
    paintMap(
      canvas,
      map,
      library,
      cell: cell,
      area: GridRect(0, 0, map.width, map.height),
      grid: false,
    );
  }

  @override
  bool shouldRepaint(_Thumbnail old) =>
      old.map != map || old.library != library;
}

class NewMapDialog extends StatefulWidget {
  const NewMapDialog({super.key});

  @override
  State<NewMapDialog> createState() => _NewMapDialogState();
}

class _NewMapDialogState extends State<NewMapDialog> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _width = TextEditingController(text: '20');
  final _height = TextEditingController(text: '30');

  @override
  void dispose() {
    _name.dispose();
    _width.dispose();
    _height.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    final name = _name.text.trim();
    Navigator.of(context).pop(
      MapDocument(
        id: newId(),
        name: name.isEmpty ? context.tr('New map', '새 지도') : name,
        map: TileMap(int.parse(_width.text), int.parse(_height.text)),
        updated: DateTime.now(),
      ),
    );
  }

  Widget _side(TextEditingController controller, String label) => TextFormField(
    controller: controller,
    keyboardType: TextInputType.number,
    decoration: InputDecoration(labelText: label),
    validator: (text) => sideError(context, text),
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.tr('New map', '새 지도')),
    scrollable: true,
    content: Form(
      key: _form,
      child: Column(
        children: [
          TextFormField(
            controller: _name,
            maxLength: 60,
            decoration: InputDecoration(labelText: context.tr('Name', '이름')),
          ),
          _side(_width, context.tr('Width (cells)', '가로(칸)')),
          _side(_height, context.tr('Height (cells)', '세로(칸)')),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final (w, h) in const [(7, 10), (20, 30), (50, 50)])
                ActionChip(
                  label: Text('$w × $h'),
                  onPressed: () {
                    _width.text = '$w';
                    _height.text = '$h';
                  },
                ),
            ],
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
        onPressed: _submit,
        child: Text(context.tr('Create', '만들기')),
      ),
    ],
  );
}
