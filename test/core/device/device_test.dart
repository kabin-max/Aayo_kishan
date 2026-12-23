import 'package:aayo_kishan/core/device/call_link.dart';
import 'package:aayo_kishan/core/device/coarse_location.dart';
import 'package:aayo_kishan/core/device/map_link.dart';
import 'package:aayo_kishan/core/device/photo_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('photo compression', () {
    final photo = Uint8List(8);

    test('stops at the first try that fits', () async {
      final tried = <int>[];
      final compressor = PhotoCompressor((_, _, quality) async {
        tried.add(quality);
        return Uint8List(quality > 60 ? 500 * 1024 : 280 * 1024);
      });
      expect((await compressor.compress(photo)).length, 280 * 1024);
      expect(tried, [85, 70, 55]);
    });

    test('uses the smallest try when none fits', () async {
      final compressor = PhotoCompressor(
        (_, longSide, _) async => Uint8List(longSide * 1024),
      );
      expect((await compressor.compress(photo)).length, 800 * 1024);
    });

    test('refuses what the server would refuse', () async {
      final tooLarge = PhotoCompressor(
        (_, _, _) async => Uint8List(3 * 1024 * 1024),
      );
      await expectLater(
        tooLarge.compress(photo),
        throwsA(isA<PhotoException>()),
      );
      final broken = PhotoCompressor((_, _, _) => throw Exception('bad'));
      await expectLater(broken.compress(photo), throwsA(isA<PhotoException>()));
    });
  });

  test('locations are rounded to about 1 km', () {
    expect(roundLocation(27.62345, 85.54999), (lat: 27.62, lng: 85.55));
  });

  test('map link', () async {
    expect(
      mapUri(27.62345, 85.54999).toString(),
      'https://www.google.com/maps/search/?api=1&query=27.62345%2C85.54999',
    );
    expect(await openMap(1, 2, launch: (_) async => true), isTrue);
    expect(
      await openMap(1, 2, launch: (_) => throw PlatformException(code: 'none')),
      isFalse,
    );
  });

  test('call link', () async {
    expect(callUri('+977 980-000 0001').toString(), 'tel:+9779800000001');
    expect(await openDialler('+977', launch: (_) async => true), isTrue);
    expect(
      await openDialler(
        '+977',
        launch: (_) => throw PlatformException(code: 'none'),
      ),
      isFalse,
    );
  });
}
