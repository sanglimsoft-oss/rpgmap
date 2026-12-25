# RPG Map Maker

Open-source app by SanglimSoft for iOS and Android. 한국어 이름: TRPG 지도 만들기

Draw dungeon and village maps for tabletop role-playing games and print them.
No account, no network access needed, no ads. Maps stay on your device.

| Maps | Editor | Export |
|---|---|---|
| <img src="docs/home.png" width="240" alt="Saved maps on the home screen"> | <img src="docs/editor.png" width="240" alt="Dungeon map with tile palette and tools"> | <img src="docs/export.png" width="240" alt="PNG and PDF export options"> |

## Features

- Square grid maps up to 200 x 200 cells, resizable later around nine anchors
- Three layers: floor, walls and structures, props
- Brush (1 to 5 cells), eraser, rectangle fill, area fill, eyedropper, rotate
  and flip, undo and redo (50 steps)
- Select an area, copy it and paste it anywhere on the map
- Fog layer to cover and reveal areas
- Built-in dungeon and village tiles, drawn in code (no third-party artwork)
- Import your own PNG tiles, one per file or cut from a tile sheet
- Grid lines and cell numbers on or off
- Export to PNG, to a one-page PDF, or to A4/Letter pages at 1 cell = 1 inch
- English and Korean, light and dark themes

For true-size prints, choose 100% ("actual size") in the print dialog.

## Code

- `lib/` — the Flutter app
- `packages/rpgmap_core/` — the logic, in pure Dart
- `test/` — app and widget tests

## Build

Requires Flutter (Dart 3.13.7 or later). iOS 15.0 or later.

```sh
flutter pub get
flutter run
```

## License

Apache-2.0. The SanglimSoft name, the app name and the icons are not included; see `NOTICE`.
