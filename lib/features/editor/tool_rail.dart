import 'package:flutter/material.dart';
import 'package:rpgmap_core/rpgmap_core.dart';

import '../../core/l10n.dart';
import 'editor_controller.dart';

String toolName(BuildContext c, EditTool tool) => switch (tool) {
  EditTool.brush => c.tr('Brush', '붓'),
  EditTool.eraser => c.tr('Eraser', '지우개'),
  EditTool.rect => c.tr('Rectangle fill', '사각 채우기'),
  EditTool.fill => c.tr('Fill area', '영역 채우기'),
  EditTool.picker => c.tr('Eyedropper', '스포이트'),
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

/// Left column: tools, brush size, orientation and layers.
class ToolRail extends StatelessWidget {
  const ToolRail({super.key, required this.controller});

  final EditorController controller;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Widget button(
      String tooltip,
      Widget icon,
      VoidCallback onPressed, {
      bool selected = false,
    }) => IconButton(
      tooltip: tooltip,
      isSelected: selected,
      style: IconButton.styleFrom(
        backgroundColor: selected ? colors.primaryContainer : null,
        foregroundColor: selected ? colors.onPrimaryContainer : null,
      ),
      icon: icon,
      onPressed: onPressed,
    );

    return Material(
      color: colors.surfaceContainerLow,
      child: SizedBox(
        width: 52,
        child: SingleChildScrollView(
          child: Column(
            children: [
              for (final tool in EditTool.values)
                button(
                  toolName(context, tool),
                  Icon(toolIcon(tool)),
                  () => controller.tool = tool,
                  selected: controller.tool == tool,
                ),
              const Divider(height: 8),
              button(
                context.tr('Brush size', '붓 크기'),
                Text('${controller.size}×'),
                () => controller.size = controller.size % 5 + 1,
              ),
              button(
                context.tr('Rotate tile', '타일 회전'),
                const Icon(Icons.rotate_90_degrees_cw_outlined),
                controller.rotate,
              ),
              button(
                context.tr('Flip left to right', '좌우 뒤집기'),
                const Icon(Icons.flip),
                controller.flipHorizontal,
                selected: controller.stamp.flipX,
              ),
              button(
                context.tr('Flip top to bottom', '상하 뒤집기'),
                const RotatedBox(quarterTurns: 1, child: Icon(Icons.flip)),
                controller.flipVertical,
                selected: controller.stamp.flipY,
              ),
              const Divider(height: 8),
              for (final layer in MapLayer.values.reversed)
                button(
                  layerName(context, layer),
                  Icon(layerIcon(layer)),
                  () => controller.layer = layer,
                  selected: controller.layer == layer,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
