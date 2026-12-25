import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:rpgmap_core/rpgmap_core.dart';
import 'package:sanglimsoft_design/sanglimsoft_design.dart';

import '../../core/l10n.dart';
import '../../render/map_renderer.dart';
import '../../tiles/builtin_tiles.dart';
import '../../tiles/tile_library.dart';
import 'editor_controller.dart';
import 'tool_rail.dart';

/// Bottom strip: tile set chips and the tiles of the active layer.
class TilePalette extends StatefulWidget {
  const TilePalette({
    super.key,
    required this.controller,
    required this.library,
    required this.onImport,
    required this.onDelete,
  });

  final EditorController controller;
  final TileLibrary library;
  final VoidCallback onImport;
  final void Function(String id) onDelete;

  @override
  State<TilePalette> createState() => _TilePaletteState();
}

class _TilePaletteState extends State<TilePalette> {
  /// `null` shows the imported tiles.
  TileSet? _set = TileSet.dungeon;

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final colors = Theme.of(context).colorScheme;
    final stamp = controller.stamp;
    final tiles = <({String id, String name, MapLayer layer})>[
      if (_set == null)
        for (final item in widget.library.custom)
          (id: item.tile.id, name: item.tile.name, layer: item.tile.layer)
      else
        for (final tile in builtinTiles)
          if (tile.set == _set && tile.layer == controller.layer)
            (
              id: tile.id,
              name: context.tr(tile.en, tile.ko),
              layer: tile.layer,
            ),
    ];

    Widget chip(TileSet? set, String label) => Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: _set == set,
        onSelected: (_) => setState(() => _set = set),
      ),
    );

    return Material(
      type: MaterialType.transparency,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                chip(TileSet.dungeon, context.tr('Dungeon', '던전')),
                chip(TileSet.village, context.tr('Village', '마을')),
                chip(null, context.tr('My tiles', '내 타일')),
                Text(
                  layerName(context, controller.layer),
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ],
            ),
          ),
          SizedBox(
            height: 64,
            child: ListView.builder(
              key: ValueKey((_set, controller.layer)),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              itemCount: tiles.length + (_set == null ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == tiles.length) {
                  return Center(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                      label: Text(context.tr('Import PNG', 'PNG 가져오기')),
                      onPressed: widget.onImport,
                    ),
                  );
                }
                final tile = tiles[index];
                final selected = tile.id == stamp.tile;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Tooltip(
                    message: tile.name,
                    child: InkWell(
                      key: ValueKey('tile-${tile.id}'),
                      onTap: () => controller.selectTile(tile.id, tile.layer),
                      onLongPress: _set == null
                          ? () => widget.onDelete(tile.id)
                          : null,
                      child: Container(
                        width: 56,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: paperColor,
                          borderRadius: slCorners,
                          border: Border.all(
                            width: selected ? 3 : 1,
                            color: selected
                                ? colors.primary
                                : colors.outlineVariant,
                          ),
                        ),
                        // The selected tile previews its rotation and flips.
                        child: Transform.rotate(
                          angle: selected ? stamp.turns * math.pi / 2 : 0,
                          child: Transform.flip(
                            flipX: selected && stamp.flipX,
                            flipY: selected && stamp.flipY,
                            child: RawImage(
                              image: widget.library.image(tile.id),
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
