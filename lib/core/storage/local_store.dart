import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../api/json.dart';
import 'secure_store.dart';

/// Small files in the app's private folder. Names begin with one of these
/// prefixes, which decide what signing out removes.
abstract final class StorePrefix {
  /// Survives sign out. Never personal data.
  static const device = 'device_';
  static const cache = 'cache_';
  static const draft = 'draft_';
  static const queue = 'queue_';
  static const request = 'request_';
}

abstract class LocalStore {
  Future<Uint8List?> read(String name);

  /// With [onlyIfExists], does nothing when the file has been deleted.
  Future<void> write(String name, Uint8List bytes, {bool onlyIfExists = false});

  Future<void> delete(String name);

  Future<List<String>> names();

  Future<void> deleteWhere(bool Function(String name) test) async {
    for (final name in await names()) {
      if (test(name)) await delete(name);
    }
  }

  /// Null when the file is missing or damaged.
  Future<Json?> readJson(String name) async {
    final bytes = await read(name);
    if (bytes == null) return null;
    try {
      return jsonDecode(utf8.decode(bytes)) as Json;
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  Future<void> writeJson(String name, Json json, {bool onlyIfExists = false}) =>
      write(name, utf8.encode(jsonEncode(json)), onlyIfExists: onlyIfExists);
}

/// Runs one operation at a time, and replaces files whole, so a crash leaves
/// either the old or the new contents.
class FileStore extends LocalStore {
  FileStore(this._openFolder);

  final Future<Directory> Function() _openFolder;
  late final Future<Directory> _folder = _openFolder().then(
    (dir) => dir.create(recursive: true),
  );
  Future<void> _last = Future.value();

  static const _temp = '.tmp';

  Future<T> _run<T>(Future<T> Function(Directory folder) action) {
    final result = _last.then((_) async => action(await _folder));
    _last = result.then((_) {}, onError: (_) {});
    return result;
  }

  File _file(Directory folder, String name) => File('${folder.path}/$name');

  @override
  Future<Uint8List?> read(String name) => _run((folder) async {
    final file = _file(folder, name);
    return await file.exists() ? file.readAsBytes() : null;
  });

  @override
  Future<void> write(
    String name,
    Uint8List bytes, {
    bool onlyIfExists = false,
  }) => _run((folder) async {
    final file = _file(folder, name);
    if (onlyIfExists && !await file.exists()) return;
    final temp = _file(folder, '$name$_temp');
    await temp.writeAsBytes(bytes, flush: true);
    await temp.rename(file.path);
  });

  @override
  Future<void> delete(String name) => _run((folder) async {
    final file = _file(folder, name);
    if (await file.exists()) await file.delete();
  });

  /// Includes leftover temporary files, so that signing out removes them too.
  @override
  Future<List<String>> names() => _run(
    (folder) async => [
      await for (final entry in folder.list())
        if (entry is File) entry.uri.pathSegments.last,
    ],
  );
}

/// Web fallback for [LocalStore] backed by [SecureStore] (browser storage).
class SecureBackedLocalStore extends LocalStore {
  SecureBackedLocalStore(this._secure);

  static const _prefix = 'ls_';
  static const _indexKey = '__ls_index__';

  final SecureStore _secure;
  Future<void> _last = Future.value();

  Future<T> _run<T>(Future<T> Function() action) {
    final result = _last.then((_) => action());
    _last = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<Set<String>> _readIndex() async {
    final raw = await _secure.read(_indexKey);
    if (raw == null) return <String>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.whereType<String>().toSet();
      }
    } on FormatException {
      return <String>{};
    }
    return <String>{};
  }

  Future<void> _writeIndex(Set<String> index) =>
      _secure.write(_indexKey, jsonEncode(index.toList()));

  @override
  Future<Uint8List?> read(String name) => _run(() async {
    final raw = await _secure.read('$_prefix$name');
    if (raw == null) return null;
    try {
      return base64Decode(raw);
    } on FormatException {
      return null;
    }
  });

  @override
  Future<void> write(
    String name,
    Uint8List bytes, {
    bool onlyIfExists = false,
  }) => _run(() async {
    final index = await _readIndex();
    if (onlyIfExists && !index.contains(name)) return;
    await _secure.write('$_prefix$name', base64Encode(bytes));
    if (index.add(name)) {
      await _writeIndex(index);
    }
  });

  @override
  Future<void> delete(String name) => _run(() async {
    await _secure.delete('$_prefix$name');
    final index = await _readIndex();
    if (index.remove(name)) {
      await _writeIndex(index);
    }
  });

  @override
  Future<List<String>> names() => _run(() async => (await _readIndex()).toList());
}
