import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:ksn_stitch_design_12_06_2026/auth/avatar_prep.dart';

Uint8List _png(int width, int height) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(48, 132, 96));
  return Uint8List.fromList(img.encodePng(image));
}

void main() {
  test('detects supported image signatures', () {
    expect(
      detectImageMime(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0])),
      'image/jpeg',
    );
    expect(
      detectImageMime(
        Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0]),
      ),
      'image/png',
    );
    expect(
      detectImageMime(
        Uint8List.fromList([
          0x52,
          0x49,
          0x46,
          0x46,
          1,
          2,
          3,
          4,
          0x57,
          0x45,
          0x42,
          0x50,
        ]),
      ),
      'image/webp',
    );
    expect(detectImageMime(Uint8List.fromList([1, 2, 3, 4])), isNull);
  });

  test('empty, oversized and unsupported input fail with specific errors', () {
    expect(
      () => prepareAvatar(Uint8List(0)),
      throwsA(
        isA<AvatarPrepException>().having(
          (e) => e.code,
          'code',
          AvatarPrepError.empty,
        ),
      ),
    );
    expect(
      () => prepareAvatar(Uint8List(kAvatarMaxBytes + 1)),
      throwsA(
        isA<AvatarPrepException>().having(
          (e) => e.code,
          'code',
          AvatarPrepError.tooLarge,
        ),
      ),
    );
    expect(
      () => prepareAvatar(Uint8List.fromList('not an image'.codeUnits)),
      throwsA(
        isA<AvatarPrepException>().having(
          (e) => e.code,
          'code',
          AvatarPrepError.unsupported,
        ),
      ),
    );
  });

  test('corrupt image with a valid signature is rejected', () {
    final corrupt = Uint8List.fromList([
      0x89,
      0x50,
      0x4E,
      0x47,
      0x0D,
      0x0A,
      0x1A,
      0x0A,
      ...List<int>.filled(24, 7),
    ]);
    expect(
      () => prepareAvatar(corrupt),
      throwsA(
        isA<AvatarPrepException>().having(
          (e) => e.code,
          'code',
          AvatarPrepError.corrupt,
        ),
      ),
    );
  });

  test('over-dimension images are rejected', () {
    final wide = _png(kAvatarMaxDimension + 8, 2);
    expect(
      () => prepareAvatar(wide),
      throwsA(
        isA<AvatarPrepException>().having(
          (e) => e.code,
          'code',
          AvatarPrepError.dimensions,
        ),
      ),
    );
  });

  test(
    'landscape, portrait and already-small photos become 512 square WebP',
    () {
      for (final size in [(900, 600), (400, 900), (256, 256)]) {
        final prepared = prepareAvatar(_png(size.$1, size.$2));
        expect(prepared.contentType, 'image/webp');
        expect(detectImageMime(prepared.bytes), 'image/webp');
        final decoded = img.decodeImage(prepared.bytes)!;
        expect(decoded.width, kAvatarSize);
        expect(decoded.height, kAvatarSize);
      }
    },
  );

  test('JPEG input is accepted and re-encoded', () {
    final image = img.Image(width: 640, height: 480);
    img.fill(image, color: img.ColorRgb8(180, 90, 40));
    final jpeg = Uint8List.fromList(img.encodeJpg(image));
    expect(detectImageMime(jpeg), 'image/jpeg');
    final prepared = prepareAvatar(jpeg);
    final decoded = img.decodeImage(prepared.bytes)!;
    expect(decoded.width, kAvatarSize);
    expect(decoded.height, kAvatarSize);
  });

  test('avatar paths are owner-scoped and UUID v4 shaped', () {
    const owner = '11111111-1111-4111-8111-111111111111';
    const prefix = '11111111-1111-4111-8111-111111111111/';
    const other = '22222222-2222-4222-8222-222222222222';
    final path = newAvatarPath(owner);
    expect(path.startsWith(prefix), isTrue);
    expect(path.endsWith('.webp'), isTrue);
    expect(isAvatarPathShape(path), isTrue);
    expect(isOwnAvatarPath(path, owner), isTrue);
    expect(isOwnAvatarPath(path, other), isFalse);

    final filename = path.substring(prefix.length);
    final parts = filename.replaceAll('.webp', '').split('-');
    expect(parts.length, 5);
    expect(parts[2][0], '4');
    expect('89ab'.contains(parts[3][0]), isTrue);

    expect(isOwnAvatarPath('../$owner/avatar.webp', owner), isFalse);
    expect(isOwnAvatarPath('$owner/avatar.webp', owner), isFalse);
    expect(isOwnAvatarPath('${owner.toUpperCase()}/x.webp', owner), isFalse);
  });
}
