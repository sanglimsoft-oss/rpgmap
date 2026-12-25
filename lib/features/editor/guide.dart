import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import 'editor_controller.dart';
import 'tool_rail.dart';

/// Explains the tools; shown on first use and from the menu.
Future<void> showGuide(BuildContext context) => showDialog<void>(
  context: context,
  builder: (context) {
    String about(EditTool tool) => switch (tool) {
      EditTool.brush => context.tr(
        'Drag to place the chosen tile.',
        '끌어서 고른 타일을 놓습니다.',
      ),
      EditTool.eraser => context.tr(
        'Removes tiles on the active layer.',
        '지금 레이어의 타일을 지웁니다.',
      ),
      EditTool.rect => context.tr(
        'Drag across corners to fill a rectangle.',
        '모서리에서 모서리로 끌어 사각형을 채웁니다.',
      ),
      EditTool.fill => context.tr(
        'Tap to fill connected identical cells.',
        '누르면 이어진 같은 칸을 채웁니다.',
      ),
      EditTool.picker => context.tr(
        'Tap a cell to reuse its tile.',
        '칸을 눌러 그 타일을 다시 씁니다.',
      ),
      EditTool.select => context.tr(
        'Drag over an area, then tap Copy. Fog is not copied.',
        '영역을 끌어 고른 뒤 복사를 누릅니다. 안개는 복사되지 않습니다.',
      ),
      EditTool.paste => context.tr(
        'Tap where the top left corner of the copy should go.',
        '복사한 것의 왼쪽 위가 놓일 칸을 누릅니다.',
      ),
      EditTool.fogHide => context.tr(
        'Covers areas players have not seen.',
        '아직 보이지 않는 곳을 가립니다.',
      ),
      EditTool.fogReveal => context.tr(
        'Removes fog where you drag.',
        '끈 자리의 안개를 걷습니다.',
      ),
      EditTool.pan => context.tr(
        'One finger moves the map. Two fingers always move and zoom.',
        '한 손가락으로 지도를 옮깁니다. 두 손가락은 언제나 이동·확대입니다.',
      ),
    };
    return AlertDialog(
      title: Text(context.tr('How to draw', '그리는 방법')),
      scrollable: true,
      content: Column(
        children: [
          for (final tool in EditTool.values)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(toolIcon(tool)),
              title: Text(toolName(context, tool)),
              subtitle: Text(about(tool)),
            ),
          Text(
            context.tr(
              'Below the tools: brush size, rotate, flip, and the three '
                  'layers. Pick tiles from the bottom strip. Hold one of your '
                  'own tiles to delete it.',
              '도구 아래에는 붓 크기, 회전, 뒤집기, 레이어 3개가 있습니다. '
                  '타일은 아래 줄에서 고릅니다. 내 타일은 길게 눌러 지웁니다.',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.tr('Got it', '확인')),
        ),
      ],
    );
  },
);
