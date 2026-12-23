import 'dart:io';

import 'package:aayo_kishan/core/device/photo_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

const uuid = '0b2f3c4d-1111-4222-8333-abcdefabcdef';

class FakeImagePicker implements ImagePicker {
  Future<XFile?> Function()? onPick;
  XFile? lost;

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) => onPick!();

  @override
  Future<LostDataResponse> retrieveLostData() async {
    final file = lost;
    lost = null;
    return file == null
        ? LostDataResponse.empty()
        : LostDataResponse(file: file);
  }

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Directory folder;
  late FakeImagePicker images;
  late DevicePhotoPicker picker;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('kisan_picker');
    images = FakeImagePicker();
    picker = DevicePhotoPicker(picker: images, openFolder: () async => folder);
  });
  tearDown(() => folder.delete(recursive: true));

  Future<File> put(String name) =>
      File('${folder.path}/$name')
          .create(recursive: true)
          .then((f) => f.writeAsBytes([1, 2]));

  List<String> left() => [
    for (final entry in folder.listSync(recursive: true))
      if (entry is File) entry.uri.pathSegments.last,
  ]..sort();

  test('deletes the original and the smaller copy after reading', () async {
    await put('other_plugin.json');
    await put('some_cache/cached.jpg');
    images.onPick = () async {
      await put('$uuid/IMG_001.jpg');
      return XFile((await put('scaled_IMG_001.jpg')).path);
    };
    expect(await picker.pick(PhotoSource.gallery), [1, 2]);
    expect(left(), ['cached.jpg', 'other_plugin.json']);
  });

  test('also when picking fails or is cancelled', () async {
    await put('left.jpg');
    images.onPick = () async => null;
    expect(await picker.pick(PhotoSource.camera), isNull);
    expect(left(), isEmpty);

    await put('left.jpg');
    images.onPick = () => throw PlatformException(code: 'camera_access_denied');
    await expectLater(
      picker.pick(PhotoSource.camera),
      throwsA(
        isA<PhotoException>().having(
          (e) => e.problem,
          'problem',
          PhotoProblem.permission,
        ),
      ),
    );
    expect(left(), isEmpty);
  });

  test('a file that is gone is a photo problem', () async {
    images.onPick = () async => XFile('${folder.path}/gone.jpg');
    await expectLater(
      picker.pick(PhotoSource.camera),
      throwsA(isA<PhotoException>()),
    );
  });

  test('a recovered photo is read, then deleted', () async {
    images.lost = XFile((await put('scaled_a.jpg')).path);
    expect(await picker.recoverLost(), [1, 2]);
    expect(left(), isEmpty);
    expect(await picker.recoverLost(), isNull);
  });

  test('sign out leaves no photo for the next user', () async {
    images.lost = XFile((await put('scaled_a.jpg')).path);
    await put('$uuid/IMG_002.HEIC');
    await picker.clearLeftovers();
    expect(left(), isEmpty);
    expect(await picker.recoverLost(), isNull);
  });
}
