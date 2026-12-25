import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import 'data/map_document.dart';
import 'data/map_store.dart';
import 'tiles/tile_library.dart';

final storeProvider = Provider<MapStore>(
  (ref) => FileMapStore(getApplicationDocumentsDirectory),
);

final mapsProvider = AsyncNotifierProvider<MapsNotifier, List<MapDocument>>(
  MapsNotifier.new,
);

class MapsNotifier extends AsyncNotifier<List<MapDocument>> {
  MapStore get _store => ref.read(storeProvider);

  @override
  Future<List<MapDocument>> build() => ref.watch(storeProvider).loadMaps();

  Future<void> save(MapDocument document) async {
    await _store.saveMap(document);
    final others = (state.value ?? const <MapDocument>[]).where(
      (m) => m.id != document.id,
    );
    state = AsyncData(
      [document, ...others]..sort((a, b) => b.updated.compareTo(a.updated)),
    );
  }

  Future<void> delete(String id) async {
    await _store.deleteMap(id);
    state = AsyncData([...?state.value?.where((m) => m.id != id)]);
  }
}

final libraryProvider = FutureProvider<TileLibrary>(
  (ref) => TileLibrary.load(ref.watch(storeProvider)),
);
