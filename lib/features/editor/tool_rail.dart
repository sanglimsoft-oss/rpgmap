import 'package:flutter/material.dart';
import 'package:rpgmap_core/rpgmap_core.dart';
import 'package:sanglimsoft_design/sanglimsoft_design.dart';

import '../../core/l10n.dart';
import 'editor_controller.dart';

String toolName(BuildContext c, EditTool tool) => switch (tool) {
  EditTool.brush => c.tr('Brush', '붓'),
  EditTool.eraser => c.tr('Eraser', '지우개'),
  EditTool.rect => c.tr('Rectangle fill', '사각 채우기'),
  EditTool.fill => c.tr('Fill area', '영역 채우기'),
  EditTool.picker => c.tr('Eyedropper', '스포이트'),
  EditTool.select => c.tr('Select area', '영역 선택'),
  EditTool.paste => c.tr('Paste where tapped', '누른 곳에 붙여넣기'),
  EditTool.fogHide => c.tr('Cover with fog', '안개로 가리기'),
  EditTool.fogReveal => c.tr('Clear fog', '안개 걷기'),
  EditTool.pan => c.tr('Move view', '화면 이동'),
};

IconData toolIcon(EditTool tool) => switch (tool) {
  EditTool.brush => Icons.brush_outlined,
  EditTool.eraser => Icons.cleaning_services_outlined,
  EditTool.rect => Icons.crop_square,
  EditTool.fill => Icons.format_color_fill,
  EditTool.picker => Icons.colorize,
  EditTool.select => Icons.highlight_alt,
  EditTool.paste => Icons.content_paste,
  EditTool.fogHide => Icons.cloud,
  EditTool.fogReveal => Icons.cloud_off_outlined,
  EditTool.pan => Icons.pan_tool_outlined,
};

String layerName(BuildContext c, MapLayer layer) => switch (layer) {
  MapLayer.floor => c.tr('Floor layer', '바닥 레이어'),
  MapLayer.structure => c.tr('Walls and structures layer', '벽·구조물 레이어'),
  MapLayer.prop => c.tr('Props layer', '소품 레이어'),
};

IconData layerIcon(MapLayer layer) => switch (layer) {
  MapLayer.floor => Icons.grid_on,
  MapLayer.structure => Icons.fence,
  MapLayer.prop => Icons.chair_outlined,
};

/// A row of tiles: tools, brush size, orientation and layers.
class ToolStrip extends StatelessWidget {
  const ToolStrip({super.key, required this.controller});

  final EditorController controller;

  @override
  Widget build(BuildContext context) {
    Widget tile(
      String tooltip,
      String label,
      VoidCallback onTap, {
      IconData? icon,
      String? value,
      bool selected = false,
    }) => Padding(
      padding: const EdgeInsets.only(right: SlGap.s),
      child: SizedBox(
        width: 92,
        child: Tooltip(
          message: tooltip,
          child: SlTile(
            label: label,
            icon: icon,
            value: value,
            selected: selected,
            onTap: onTap,
          ),
        ),
      ),
    );

    return SizedBox(
      height: 44 + MediaQuery.textScalerOf(context).scale(28),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: SlGap.m),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final tool in EditTool.values) ...[
              if (tool != EditTool.paste || controller.canPaste)
                tile(
                  toolName(context, tool),
                  _shortName(context, tool),
                  () => controller.tool = tool,
                  icon: toolIcon(tool),
                  selected: controller.tool == tool,
                ),
              if (tool == EditTool.select && controller.canCopy)
                tile(
                  context.tr('Copy the selected area', '선택한 영역 복사'),
                  context.tr('Copy', '복사'),
                  controller.copy,
                  icon: Icons.copy,
                ),
            ],
            tile(
              context.tr('Brush size', '붓 크기'),
              context.tr('Size', '크기'),
              () => controller.size = controller.size % 5 + 1,
              value: '${controller.size}×',
            ),
            tile(
              context.tr('Rotate tile', '타일 회전'),
              context.tr('Rotate', '회전'),
              controller.rotate,
              icon: Icons.rotate_90_degrees_cw_outlined,
            ),
            tile(
              context.tr('Flip left to right', '좌우 뒤집기'),
              context.tr('Mirror', '좌우'),
              controller.flipHorizontal,
              icon: Icons.flip,
              selected: controller.stamp.flipX,
            ),
            tile(
              context.tr('Flip top to bottom', '상하 뒤집기'),
              context.tr('Flip', '상하'),
              controller.flipVertical,
              icon: Icons.swap_vert,
              selected: controller.stamp.flipY,
            ),
            for (final layer in MapLayer.values.reversed)
              tile(
                layerName(context, layer),
                switch (layer) {
                  MapLayer.floor => context.tr('Floor', '바닥'),
                  MapLayer.structure => context.tr('Walls', '벽'),
                  MapLayer.prop => context.tr('Props', '소품'),
                },
                () => controller.layer = layer,
                icon: layerIcon(layer),
                selected: controller.layer == layer,
              ),
          ],
        ),
      ),
    );
  }

  String _shortName(BuildContext c, EditTool tool) => switch (tool) {
    EditTool.brush => c.tr('Brush', '붓'),
    EditTool.eraser => c.tr('Eraser', '지우개'),
    EditTool.rect => c.tr('Box', '사각'),
    EditTool.fill => c.tr('Fill', '채우기'),
    EditTool.picker => c.tr('Pick', '스포이트'),
    EditTool.select => c.tr('Select', '선택'),
    EditTool.paste => c.tr('Paste', '붙여넣기'),
    EditTool.fogHide => c.tr('Fog', '안개'),
    EditTool.fogReveal => c.tr('Unfog', '걷기'),
    EditTool.pan => c.tr('Move', '이동'),
  };
}
