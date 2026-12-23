import 'dart:io';
import 'dart:typed_data';

import 'package:aayo_kishan/core/storage/local_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory folder;
  late FileStore store;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('kisan_test');
    store = FileStore(() async => Directory('${folder.path}/store'));
  });
  tearDown(() => folder.delete(recursive: true));

  test('writes, replaces and reads after a restart', () async {
    await store.writeJson('cache_a.json', {'name': 'आलु'});
    await store.writeJson('cache_a.json', {'name': 'काउली'});
    final again = FileStore(() async => Directory('${folder.path}/store'));
    expect(await again.readJson('cache_a.json'), {'name': 'काउली'});
    expect(await again.names(), ['cache_a.json']);
  });

  test('damaged and missing files read as null', () async {
    expect(await store.readJson('cache_a.json'), isNull);
    await store.write('cache_a.json', Uint8List.fromList([123, 1]));
    expect(await store.readJson('cache_a.json'), isNull);
  });

  test('onlyIfExists never brings a deleted file back', () async {
    await store.writeJson('queue_a.json', {});
    await store.delete('queue_a.json');
    await store.writeJson('queue_a.json', {}, onlyIfExists: true);
    expect(await store.names(), isEmpty);
  });

  test('deletes by prefix', () async {
    await store.writeJson('cache_a.json', {});
    await store.writeJson('device_b.json', {});
    await store.deleteWhere((n) => !n.startsWith(StorePrefix.device));
    expect(await store.names(), ['device_b.json']);
  });
}
