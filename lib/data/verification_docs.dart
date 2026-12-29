import 'dart:math';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../models/agent_services.dart';

class VerificationDocPick {
  const VerificationDocPick({required this.bytes, required this.name});

  final Uint8List bytes;
  final String name;
}

Future<VerificationDocPick?> pickVerificationDocument() async {
  final file = await FilePicker.pickFile(
    dialogTitle: 'Choose a verification document',
    type: FileType.custom,
    allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
  );
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  return VerificationDocPick(bytes: bytes, name: file.name);
}

({String mime, String extension})? detectVerificationDocMime(Uint8List bytes) {
  bool startsWith(List<int> prefix, [int offset = 0]) {
    if (bytes.length < offset + prefix.length) return false;
    for (var i = 0; i < prefix.length; i++) {
      if (bytes[offset + i] != prefix[i]) return false;
    }
    return true;
  }

  if (startsWith(const [0xFF, 0xD8, 0xFF])) {
    return (mime: 'image/jpeg', extension: 'jpg');
  }
  if (startsWith(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
    return (mime: 'image/png', extension: 'png');
  }
  if (startsWith(const [0x52, 0x49, 0x46, 0x46]) &&
      startsWith(const [0x57, 0x45, 0x42, 0x50], 8)) {
    return (mime: 'image/webp', extension: 'webp');
  }
  if (startsWith(const [0x25, 0x50, 0x44, 0x46])) {
    return (mime: 'application/pdf', extension: 'pdf');
  }
  return null;
}

/// Returns a user-facing reason when a picked file cannot be uploaded.
String? verificationDocPickError(VerificationDocPick pick) {
  if (pick.bytes.isEmpty) {
    return 'That file is empty. Choose a JPEG, PNG, WebP, or PDF document.';
  }
  if (pick.bytes.length > kVerificationDocMaxBytes) {
    return 'That file is larger than 5 MB. Choose a smaller document.';
  }
  if (detectVerificationDocMime(pick.bytes) == null) {
    return 'Choose a JPEG, PNG, WebP, or PDF document.';
  }
  return null;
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

final RegExp _verificationDocPathShape = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/'
  r'[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.'
  r'(pdf|jpg|png|webp)$',
);

String newVerificationDocPath(String ownerId, String extension) =>
    '${ownerId.toLowerCase()}/${_uuidV4()}.$extension';

bool isOwnVerificationDocPath(String path, String ownerId) {
  final lowered = path.toLowerCase();
  return _verificationDocPathShape.hasMatch(lowered) &&
      lowered.startsWith('${ownerId.toLowerCase()}/');
}
