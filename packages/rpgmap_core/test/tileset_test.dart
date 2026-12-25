import 'package:rpgmap_core/rpgmap_core.dart';
import 'package:test/test.dart';

void main() {
  Map<String, Object?> doc([Map<String, Object?> extra = const {}]) => {
        'version': 1,
        'name': 'Dungeon',
        'tiles': <Object?>[
          <String, Object?>{
            'id': 'stone',
            'layer': 'floor',
            'image': 'art/a.png',
            ...extra,
          },
        ],
      };

  test('parses and round trips', () {
    final set = Tileset.fromJson(doc({'column': 2, 'unknown': true}));
    expect(set['stone']!.name, 'stone');
    expect(set['stone']!.column, 2);
    expect(set['none'], isNull);
    expect(Tileset.fromJson(set.toJson()).toJson(), set.toJson());
  });

  test('rejects broken files', () {
    for (final extra in <Map<String, Object?>>[
      {'id': ''},
      {'layer': 'roof'},
      {'image': '../secret.png'},
      {'image': '/etc/a.png'},
      {'image': 'https://example.com/a.png'},
      {'row': -1},
    ]) {
      expect(() => Tileset.fromJson(doc(extra)), throwsFormatException,
          reason: '$extra');
    }
    final twice = doc();
    final tiles = twice['tiles'] as List<Object?>;
    tiles.add(tiles.first);
    expect(() => Tileset.fromJson(twice), throwsFormatException);
  });

  test('slices a grid with margin and spacing', () {
    // (100 - 4 + 2) ~/ 34 = 2 columns, (70 - 4 + 2) ~/ 34 = 2 rows.
    final slices = sliceGrid(
        imageWidth: 100,
        imageHeight: 70,
        tileWidth: 32,
        tileHeight: 32,
        margin: 2,
        spacing: 2);
    expect(slices, hasLength(4));
    expect(slices.last,
        (column: 1, row: 1, left: 36, top: 36, width: 32, height: 32));
    expect(
        sliceGrid(
            imageWidth: 10, imageHeight: 10, tileWidth: 32, tileHeight: 32),
        isEmpty);
    expect(
        () => sliceGrid(
            imageWidth: 10, imageHeight: 10, tileWidth: 0, tileHeight: 1),
        throwsArgumentError);
    expect(
        () => sliceGrid(
            imageWidth: 5000, imageHeight: 5000, tileWidth: 1, tileHeight: 1),
        throwsArgumentError);
  });
}
