import 'dart:math';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

import 'verification_docs.dart';

const String kListingPhotoBucket = 'listing-photos';
const String kListingDocBucket = 'listing-docs';
const int kListingPhotoMaxBytes = 5 * 1024 * 1024;
const int kListingMaxPhotos = 8;

const List<String> kListingPaymentTerms = [
  'Spot Cash',
  'Bank Financing',
  'Pag-IBIG',
  'In-house Installment',
];

const List<String> kListingUtilityOptions = [
  'Paved Road',
  'Electricity',
  'Water Line',
  'Fiber Internet',
];

const List<String> _kPipeUtilities = [
  'Electricity',
  'Water Line',
  'Fiber Internet',
];

String roadAccessFromTokens(Iterable<String> tokens) =>
    tokens.where((token) => !_kPipeUtilities.contains(token)).join(', ');

String utilitiesFromTokens(Iterable<String> tokens) =>
    tokens.where(_kPipeUtilities.contains).join(', ');

List<String> utilityTokensFromListing(String? roadAccess, String? utilities) {
  final out = <String>[];
  for (final raw in [roadAccess, utilities]) {
    if (raw == null) continue;
    for (final part in raw.split(',')) {
      final token = part.trim();
      if (token.isNotEmpty && !out.contains(token)) out.add(token);
    }
  }
  return out;
}

class ListingPhotoPick {
  const ListingPhotoPick({required this.bytes, required this.name});

  final Uint8List bytes;
  final String name;
}

typedef ListingPhotoPicker = Future<List<ListingPhotoPick>> Function(int limit);
typedef ListingDocPicker = Future<VerificationDocPick?> Function();

Future<List<ListingPhotoPick>> pickListingPhotos(int limit) async {
  if (limit <= 0) return const [];
  final files = await ImagePicker().pickMultiImage(
    limit: limit,
    maxWidth: 1920,
    imageQuality: 85,
  );
  final out = <ListingPhotoPick>[];
  for (final file in files) {
    final bytes = await file.readAsBytes();
    out.add(ListingPhotoPick(bytes: bytes, name: file.name));
  }
  return out;
}

Future<VerificationDocPick?> pickListingDocument() async {
  final file = await FilePicker.pickFile(
    dialogTitle: 'Choose a listing document',
    type: FileType.custom,
    allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
  );
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  return VerificationDocPick(bytes: bytes, name: file.name);
}

({String mime, String extension})? detectListingPhotoMime(Uint8List bytes) {
  final detected = detectVerificationDocMime(bytes);
  if (detected == null || detected.mime == 'application/pdf') return null;
  return detected;
}

String? listingPhotoPickError(ListingPhotoPick pick) {
  if (pick.bytes.isEmpty) {
    return 'That photo is empty. Choose a JPEG, PNG, or WebP image.';
  }
  if (pick.bytes.length > kListingPhotoMaxBytes) {
    return 'That photo is larger than 5 MB. Choose a smaller image.';
  }
  if (detectListingPhotoMime(pick.bytes) == null) {
    return 'Choose a JPEG, PNG, or WebP photo.';
  }
  return null;
}

String? listingDocPickError(VerificationDocPick pick) =>
    verificationDocPickError(pick);

String _uuidV4() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0F) | 0x40;
  bytes[8] = (bytes[8] & 0x3F) | 0x80;
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

String newListingDocPath(String ownerId, String extension) =>
    '${ownerId.toLowerCase()}/${_uuidV4()}.$extension';

String newListingPhotoPath(String ownerId, String extension) =>
    '${ownerId.toLowerCase()}/${_uuidV4()}.$extension';
