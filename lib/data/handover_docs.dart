import 'dart:math';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../models/handover.dart';
import 'verification_docs.dart';

class HandoverDocPick {
  const HandoverDocPick({required this.bytes, required this.name});

  final Uint8List bytes;
  final String name;
}

Future<HandoverDocPick?> pickHandoverDocument() async {
  final file = await FilePicker.pickFile(
    dialogTitle: 'Choose a closing document',
    type: FileType.custom,
    allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
  );
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  return HandoverDocPick(bytes: bytes, name: file.name);
}

({String mime, String extension})? detectHandoverDocMime(Uint8List bytes) =>
    detectVerificationDocMime(bytes);

String? handoverDocPickError(HandoverDocPick pick) {
  if (pick.bytes.isEmpty) {
    return 'That file is empty. Choose a JPEG, PNG, WebP, or PDF document.';
  }
  if (pick.bytes.length > kHandoverDocMaxBytes) {
    return 'That file is larger than 5 MB. Choose a smaller document.';
  }
  if (detectHandoverDocMime(pick.bytes) == null) {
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

String newHandoverDocPath(String reservationId, String extension) =>
    '${reservationId.toLowerCase()}/${_uuidV4()}.$extension';

String handoverPacketLink(String reference) =>
    '/buyer/reservations/${Uri.encodeComponent(reference.trim())}/handover';
