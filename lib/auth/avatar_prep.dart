import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

const int kAvatarMaxBytes = 5 * 1024 * 1024;
const int kAvatarSize = 512;
const int kAvatarMaxDimension = 8192;
const int kAvatarMaxPixels = 40000000;

enum AvatarPrepError {
  empty,
  tooLarge,
  unsupported,
  corrupt,
  dimensions,
  encode,
}

class AvatarPrepException implements Exception {
  const AvatarPrepException(this.code);

  static const Map<AvatarPrepError, String> _messages = {
    AvatarPrepError.empty:
        'That file is empty. Choose a JPEG, PNG, or WebP photo.',
    AvatarPrepError.tooLarge:
        'That photo is larger than 5 MB. Choose a smaller image.',
    AvatarPrepError.unsupported: 'Choose a JPEG, PNG, or WebP photo.',
    AvatarPrepError.corrupt:
        'We could not read that image. Choose a different JPEG, PNG, or WebP photo.',
    AvatarPrepError.dimensions:
        'That image is too large to process. Choose one under 8192 pixels per side.',
    AvatarPrepError.encode:
        'We could not prepare that photo. Choose a different JPEG, PNG, or WebP photo.',
  };

  final AvatarPrepError code;
  String get message => _messages[code] ?? '';

  @override
  String toString() => message;
}

class PreparedAvatar {
  const PreparedAvatar({required this.bytes, required this.contentType});

  final Uint8List bytes;
  final String contentType;
}

String? detectImageMime(Uint8List bytes) {
  if (bytes.length >= 3 &&
      bytes[0] == 0xFF &&
      bytes[1] == 0xD8 &&
      bytes[2] == 0xFF) {
    return 'image/jpeg';
  }
  if (bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47 &&
      bytes[4] == 0x0D &&
      bytes[5] == 0x0A &&
      bytes[6] == 0x1A &&
      bytes[7] == 0x0A) {
    return 'image/png';
  }
  if (bytes.length >= 12 &&
      bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50) {
    return 'image/webp';
  }
  return null;
}

PreparedAvatar prepareAvatar(Uint8List source) {
  if (source.isEmpty) {
    throw const AvatarPrepException(AvatarPrepError.empty);
  }
  if (source.length > kAvatarMaxBytes) {
    throw const AvatarPrepException(AvatarPrepError.tooLarge);
  }
  if (detectImageMime(source) == null) {
    throw const AvatarPrepException(AvatarPrepError.unsupported);
  }

  final img.Image? decoded;
  try {
    decoded = img.decodeImage(source);
  } catch (_) {
    throw const AvatarPrepException(AvatarPrepError.corrupt);
  }
  if (decoded == null) {
    throw const AvatarPrepException(AvatarPrepError.corrupt);
  }
  final width = decoded.width;
  final height = decoded.height;
  if (width <= 0 ||
      height <= 0 ||
      width > kAvatarMaxDimension ||
      height > kAvatarMaxDimension ||
      width * height > kAvatarMaxPixels) {
    throw const AvatarPrepException(AvatarPrepError.dimensions);
  }

  try {
    final oriented = img.bakeOrientation(decoded);
    final side = min(oriented.width, oriented.height);
    final x = (oriented.width - side) ~/ 2;
    final y = (oriented.height - side) ~/ 2;
    final square = img.copyCrop(
      oriented,
      x: x,
      y: y,
      width: side,
      height: side,
    );
    final resized = img.copyResize(
      square,
      width: kAvatarSize,
      height: kAvatarSize,
      interpolation: img.Interpolation.average,
    );
    final encoded = img.encodeWebP(resized, lossless: false, quality: 86);
    return PreparedAvatar(bytes: encoded, contentType: 'image/webp');
  } catch (_) {
    throw const AvatarPrepException(AvatarPrepError.encode);
  }
}

String _uuidV4() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0F) | 0x40;
  bytes[8] = (bytes[8] & 0x3F) | 0x80;
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

final RegExp _avatarPathShape = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/'
  r'[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.'
  r'(webp|jpg|png)$',
);

String newAvatarPath(String ownerId) =>
    '${ownerId.toLowerCase()}/${_uuidV4()}.webp';

bool isOwnAvatarPath(String path, String ownerId) {
  final lowered = path.toLowerCase();
  return isAvatarPathShape(lowered) &&
      lowered.startsWith('${ownerId.toLowerCase()}/');
}

bool isAvatarPathShape(String path) => _avatarPathShape.hasMatch(path);
