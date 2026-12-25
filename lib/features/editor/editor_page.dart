import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sanglimsoft_design/sanglimsoft_design.dart';
import 'package:rpgmap_core/rpgmap_core.dart';

import '../../core/l10n.dart';
import '../../data/map_document.dart';
import '../../providers.dart';
import '../../tiles/tile_library.dart';
import '../export/export_page.dart';
import '../map_settings/map_settings_page.dart';
import '../tiles/import_tiles.dart';
import 'editor_controller.dart';
import 'guide.dart';
import 'map_canvas.dart';
import 'tile_palette.dart';
import 'tool_rail.dart';

class EditorPage extends ConsumerStatefulWidget {
  const EditorPage({super.key, required this.document});

  final MapDocument document;

  @override
  ConsumerState<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends ConsumerState<EditorPage> {
  late final EditorController _controller = EditorController(widget.document);
  late final MapsNotifier _maps = ref.read(mapsProvider.notifier);
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onInactive: () => unawaited(_save()),
  );
  Timer? _timer;
  int _saved = 0;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_scheduleSave);
    _lifecycle;
    WidgetsBinding.instance.addPostFrameCallback((_) => _firstRun());
  }

  Future<void> _firstRun() async {
    final store = ref.read(storeProvider);
    if (await store.guideSeen() || !mounted) return;
    await showGuide(context);
    await store.setGuideSeen();
  }

  void _scheduleSave() {
    if (_controller.revision == _saved) return;
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 1), () => unawaited(_save()));
  }

  Future<void> _save() async {
    _timer?.cancel();
    final revision = _controller.revision;
    if (revision == _saved) return;
    _saved = revision;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final failed = context.tr('Could not save the map.', '지도를 저장하지 못했습니다.');
    try {
      await _maps.save(_controller.document);
    } on Exception {
      _saved = -1;
      messenger?.showSnackBar(SnackBar(content: Text(failed)));
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _delete(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.tr('Delete this tile?', '이 타일을 지울까요?')),
        content: Text(
          context.tr(
            'Cells that use it will show a red placeholder.',
            '이 타일을 쓴 칸은 빨간 표시로 바뀝니다.',
          ),
        ),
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
    if (ok != true || !mounted) return;
    // The container outlives this page if it is closed while deleting.
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.tr('Could not delete the tile.', '타일을 지우지 못했습니다.');
    try {
      await ref.read(storeProvider).deleteTile(id);
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
      return;
    }
    if (mounted) _controller.forgetTile(id);
    container.invalidate(libraryProvider);
  }

  void _export(TileLibrary library) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          ExportPage(document: _controller.document, library: library),
    ),
  );

  Future<void> _menu(String value, TileLibrary library) async {
    final map = _controller.map;
    final document = _controller.document;
    switch (value) {
      case 'settings':
        final result = await Navigator.of(context).push<MapSettings>(
          MaterialPageRoute(
            builder: (_) => MapSettingsPage(document: document),
          ),
        );
        if (result == null) return;
        _controller.updateDocument(
          name: result.name,
          showGrid: result.showGrid,
          showNumbers: result.showNumbers,
        );
        if (result.width != map.width || result.height != map.height) {
          _controller.replaceMap(
            resizeMap(map, result.width, result.height, result.anchor),
          );
        }
      case 'grid':
        _controller.updateDocument(showGrid: !document.showGrid);
      case 'numbers':
        _controller.updateDocument(showNumbers: !document.showNumbers);
      case 'hideAll' || 'revealAll':
        _controller.replaceMap(
          fillFog(
            map,
            GridRect(0, 0, map.width, map.height),
            hidden: value == 'hideAll',
          ),
        );
      case 'help':
        await showGuide(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loaded = ref.watch(libraryProvider);
    final library = loaded.value;
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) unawaited(_save());
      },
      child: _Watch(
        controller: _controller,
        builder: (context) {
          final document = _controller.document;
          return Scaffold(
            appBar: AppBar(
              titleSpacing: 0,
              title: Text(document.name, overflow: TextOverflow.ellipsis),
              actions: [
                IconButton(
                  tooltip: context.tr('Undo', '실행 취소'),
                  icon: const Icon(Icons.undo),
                  onPressed: _controller.canUndo ? _controller.undo : null,
                ),
                IconButton(
                  tooltip: context.tr('Redo', '다시 실행'),
                  icon: const Icon(Icons.redo),
                  onPressed: _controller.canRedo ? _controller.redo : null,
                ),
                PopupMenuButton<String>(
                  onSelected: (value) => _menu(value, library!),
                  enabled: library != null,
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'settings',
                      child: Text(context.tr('Map settings', '지도 설정')),
                    ),
                    CheckedPopupMenuItem(
                      value: 'grid',
                      checked: document.showGrid,
                      child: Text(context.tr('Grid lines', '격자선')),
                    ),
                    CheckedPopupMenuItem(
                      value: 'numbers',
                      checked: document.showNumbers,
                      child: Text(context.tr('Cell numbers', '칸 번호')),
                    ),
                    PopupMenuItem(
                      value: 'hideAll',
                      child: Text(context.tr('Fog everything', '전부 가리기')),
                    ),
                    PopupMenuItem(
                      value: 'revealAll',
                      child: Text(context.tr('Clear all fog', '안개 모두 걷기')),
                    ),
                    PopupMenuItem(
                      value: 'help',
                      child: Text(context.tr('How to draw', '그리는 방법')),
                    ),
                  ],
                ),
              ],
            ),
            bottomNavigationBar: ActionDock(
              action: ActionDot(
                icon: Icons.ios_share,
                tooltip: context.tr('Export', '내보내기'),
                onPressed: library == null ? null : () => _export(library),
              ),
              title: context.tr('Export', '내보내기'),
              caption: context.tr('Print at 1 cell = 1 inch', '1칸 = 1인치 인쇄'),
              onTap: library == null ? null : () => _export(library),
            ),
            body: library == null
                ? Center(
                    child: loaded.hasError
                        ? FilledButton.tonal(
                            onPressed: () => ref.invalidate(libraryProvider),
                            child: Text(
                              context.tr(
                                'Could not load tiles. Retry',
                                '타일을 불러오지 못함. 다시 시도',
                              ),
                            ),
                          )
                        : const CircularProgressIndicator(),
                  )
                : SafeArea(
                    top: false,
                    bottom: false,
                    child: Column(
                      children: [
                        Expanded(
                          child: MapCanvas(
                            // A resize refits the view.
                            key: ValueKey((
                              _controller.map.width,
                              _controller.map.height,
                            )),
                            controller: _controller,
                            library: library,
                          ),
                        ),
                        ToolStrip(controller: _controller),
                        TilePalette(
                          controller: _controller,
                          library: library,
                          onImport: () => importTiles(context, ref),
                          onDelete: _delete,
                        ),
                      ],
                    ),
                  ),
          );
        },
      ),
    );
  }
}

/// Rebuilds when the header or the tools change, not for every painted cell.
class _Watch extends StatefulWidget {
  const _Watch({required this.controller, required this.builder});

  final EditorController controller;
  final WidgetBuilder builder;

  @override
  State<_Watch> createState() => _WatchState();
}

class _WatchState extends State<_Watch> {
  late var _shown = _read();

  Object _read() {
    final c = widget.controller;
    return (
      c.tool,
      c.layer,
      c.size,
      c.stamp,
      c.canUndo,
      c.canRedo,
      c.canCopy,
      c.canPaste,
      c.document.name,
      c.document.showGrid,
      c.document.showNumbers,
      c.map.width,
      c.map.height,
    );
  }

  void _changed() {
    final next = _read();
    if (next != _shown) setState(() => _shown = next);
  }

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}
