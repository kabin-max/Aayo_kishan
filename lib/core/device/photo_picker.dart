import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

enum PhotoSource { camera, gallery }

enum PhotoProblem { permission, unreadable }

class PhotoException implements Exception {
  const PhotoException(this.problem);

  final PhotoProblem problem;
}

abstract interface class PhotoPicker {
  /// Null when the user backs out.
  Future<Uint8List?> pick(PhotoSource source);

  /// The photo taken just before Android closed the app to free memory.
  Future<Uint8List?> recoverLost();

  /// Deletes every copy the picker left on this phone. Never throws.
  Future<void> clearLeftovers();
}

/// Where the picker puts its copies. `getTemporaryDirectory` is another
/// folder on iOS.
Future<Directory> _pickerFolder() async =>
    defaultTargetPlatform == TargetPlatform.iOS
    ? Directory.systemTemp
    : getTemporaryDirectory();

class DevicePhotoPicker implements PhotoPicker {
  DevicePhotoPicker({ImagePicker? picker, this._openFolder = _pickerFolder})
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;
  final Future<Directory> Function() _openFolder;

  @override
  Future<Uint8List?> pick(PhotoSource source) async {
    try {
      final file = await _picker.pickImage(
        source: switch (source) {
          PhotoSource.camera => ImageSource.camera,
          PhotoSource.gallery => ImageSource.gallery,
        },
        maxWidth: 2000,
        maxHeight: 2000,
        requestFullMetadata: false,
      );
      return await file?.readAsBytes();
    } on PlatformException catch (error) {
      throw PhotoException(
        error.code.contains('access_denied')
            ? PhotoProblem.permission
            : PhotoProblem.unreadable,
      );
    } on FileSystemException {
      throw const PhotoException(PhotoProblem.unreadable);
    } finally {
      await _deleteCopies();
    }
  }

  @override
  Future<Uint8List?> recoverLost() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      final lost = await _picker.retrieveLostData();
      return await lost.file?.readAsBytes();
    } on Exception {
      return null;
    } finally {
      await _deleteCopies();
    }
  }

  /// Also makes Android forget a lost photo, so the next user cannot get it.
  @override
  Future<void> clearLeftovers() => recoverLost().then((_) => _deleteCopies());

  static final _photo = RegExp(
    r'\.(jpe?g|png|webp|gif|hei[cf]|bmp)$',
    caseSensitive: false,
  );
  static final _uuid = RegExp(r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$');

  /// The picker keeps the original from the gallery in a folder of its own,
  /// next to the smaller copy it returns. Both can hold the GPS position.
  Future<void> _deleteCopies() async {
    if (kIsWeb) return;
    try {
      await for (final entry in (await _openFolder()).list()) {
        final name = entry.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
        final isCopy = entry is Directory
            ? _uuid.hasMatch(name)
            : _photo.hasMatch(name);
        if (!isCopy) continue;
        try {
          await entry.delete(recursive: true);
        } on FileSystemException {
          continue; // Tried again after the next photo.
        }
      }
    } on Exception {
      return;
    }
  }
}

typedef EncodePhoto = Future<Uint8List> Function(
  Uint8List photo,
  int longSide,
  int quality,
);

/// Re-encodes to JPEG, which also drops GPS and other hidden details.
Future<Uint8List> _encode(Uint8List photo, int longSide, int quality) =>
    FlutterImageCompress.compressWithList(
      photo,
      minWidth: longSide,
      minHeight: longSide,
      quality: quality,
    );

class PhotoCompressor {
  const PhotoCompressor([this._encoder = _encode]);

  static const targetBytes = 300 * 1024;

  /// The server's limit.
  static const maxBytes = 2 * 1024 * 1024;

  static const _steps = [
    (1280, 85),
    (1280, 70),
    (1280, 55),
    (1024, 55),
    (800, 50),
  ];

  final EncodePhoto _encoder;

  /// Keeps the best quality that fits [targetBytes], or else the smallest try.
  Future<Uint8List> compress(Uint8List photo) async {
    Uint8List? smallest;
    try {
      for (final (longSide, quality) in _steps) {
        final result = await _encoder(photo, longSide, quality);
        if (result.isEmpty) break;
        if (result.length <= targetBytes) return result;
        if (smallest == null || result.length < smallest.length) {
          smallest = result;
        }
      }
    } on Exception {
      throw const PhotoException(PhotoProblem.unreadable);
    }
    if (smallest == null || smallest.length > maxBytes) {
      throw const PhotoException(PhotoProblem.unreadable);
    }
    return smallest;
  }
}
