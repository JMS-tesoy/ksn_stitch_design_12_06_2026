import 'dart:typed_data';

import 'negotiation.dart';

const String kHandoverBucket = 'handover-docs';
const int kHandoverDocMaxBytes = 5 * 1024 * 1024;

const List<({String id, String title})> kHandoverDocumentDefs = [
  (id: 'tct', title: 'Transfer Certificate of Title'),
  (id: 'ecar', title: 'BIR eCAR & Tax Clearance'),
  (id: 'doas', title: 'Notarized Deed of Absolute Sale'),
  (id: 'tax_declaration', title: 'Updated Assessor Tax Declaration'),
  (id: 'survey_plan', title: 'Signed Relocation Survey Plan'),
];

const List<String> kHandoverChecklistIds = [
  'electricity_meter',
  'water_district',
  'amilyar_reminder',
];

List<({String id, String label})> handoverChecklistItems({
  required String city,
  int? year,
}) {
  final place = city.trim();
  final nextYear = (year ?? DateTime.now().year) + 1;
  return [
    (id: 'electricity_meter', label: 'NORECO II electricity meter transfer'),
    (
      id: 'water_district',
      label: place.isEmpty
          ? 'Water district application'
          : '$place Water District application',
    ),
    (id: 'amilyar_reminder', label: 'Set $nextYear Amilyar (RPT) reminder'),
  ];
}

final RegExp _handoverDocPathShape = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/'
  r'[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.'
  r'(pdf|jpg|png|webp)$',
);

bool isValidHandoverDocPath(String path, String reservationId) {
  final lowered = path.toLowerCase();
  return _handoverDocPathShape.hasMatch(lowered) &&
      lowered.startsWith('${reservationId.toLowerCase()}/');
}

enum HandoverDocumentStatus { pending, ready }

class HandoverDocument {
  const HandoverDocument({
    required this.id,
    required this.title,
    required this.detail,
    required this.status,
    required this.storagePath,
    required this.fileName,
    this.updatedAt,
  });

  final String id, title, detail;
  final HandoverDocumentStatus status;
  final String storagePath, fileName;
  final String? updatedAt;

  bool get isReady => status == HandoverDocumentStatus.ready;
  bool get isPdf => storagePath.toLowerCase().endsWith('.pdf');

  String get displayDetail {
    final trimmed = detail.trim();
    if (trimmed.isNotEmpty) return trimmed;
    return isReady
        ? 'Verified by your KSN advisor'
        : 'Awaiting upload from your KSN advisor';
  }

  String get extension {
    final path = storagePath.toLowerCase();
    final dot = path.lastIndexOf('.');
    if (dot < 0 || dot == path.length - 1) return 'bin';
    return path.substring(dot + 1);
  }

  String get mime => switch (extension) {
    'pdf' => 'application/pdf',
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    'webp' => 'image/webp',
    _ => 'application/octet-stream',
  };

  String get downloadName {
    final base = fileName.split(RegExp(r'[/\\]')).last.trim();
    if (base.isNotEmpty) return base;
    return '$id.$extension';
  }
}

class HandoverPacket {
  const HandoverPacket({
    required this.reservationId,
    required this.listingId,
    required this.buyerId,
    required this.agentId,
    required this.documents,
    required this.checklist,
    this.checkInScheduled = false,
    this.handoverSentAt,
    this.updatedAt,
  });

  final String reservationId, listingId, buyerId, agentId;
  final List<HandoverDocument> documents;
  final Map<String, bool> checklist;
  final bool checkInScheduled;
  final String? handoverSentAt;
  final String? updatedAt;

  bool get isSent => handoverSentAt != null;

  static String _s(dynamic v) => v is String ? v : (v == null ? '' : '$v');

  static Map<String, dynamic> _map(dynamic v) =>
      v is Map ? Map<String, dynamic>.from(v) : const <String, dynamic>{};

  static String? _stamp(dynamic v) {
    final value = _s(v).trim();
    return value.isEmpty ? null : value;
  }

  static HandoverDocument _document(
    ({String id, String title}) def,
    dynamic raw,
    String reservationId,
  ) {
    final map = _map(raw);
    final rawPath = _s(map['path']);
    final validPath = isValidHandoverDocPath(rawPath, reservationId);
    final ready = _s(map['status']) == 'ready' && validPath;
    return HandoverDocument(
      id: def.id,
      title: def.title,
      detail: _s(map['detail']),
      status: ready
          ? HandoverDocumentStatus.ready
          : HandoverDocumentStatus.pending,
      storagePath: ready ? rawPath : '',
      fileName: ready ? _s(map['name']) : '',
      updatedAt: ready ? _stamp(map['updated_at']) : null,
    );
  }

  factory HandoverPacket.fromRow(Map<String, dynamic> row) {
    final reservationId = _s(row['reservation_id']);
    final rawDocs = _map(row['documents']);
    final rawChecklist = _map(row['buyer_checklist']);
    return HandoverPacket(
      reservationId: reservationId,
      listingId: _s(row['listing_id']),
      buyerId: _s(row['buyer_id']),
      agentId: _s(row['agent_id']),
      documents: [
        for (final def in kHandoverDocumentDefs)
          _document(def, rawDocs[def.id], reservationId),
      ],
      checklist: {
        for (final id in kHandoverChecklistIds) id: rawChecklist[id] == true,
      },
      checkInScheduled: row['check_in_scheduled'] == true,
      handoverSentAt: _stamp(row['handover_sent_at']),
      updatedAt: _stamp(row['updated_at']),
    );
  }

  factory HandoverPacket.pendingFor(Reservation reservation) => HandoverPacket(
    reservationId: reservation.id,
    listingId: reservation.listingId,
    buyerId: reservation.buyerId,
    agentId: reservation.agentId,
    documents: [
      for (final def in kHandoverDocumentDefs)
        HandoverDocument(
          id: def.id,
          title: def.title,
          detail: '',
          status: HandoverDocumentStatus.pending,
          storagePath: '',
          fileName: '',
        ),
    ],
    checklist: {for (final id in kHandoverChecklistIds) id: false},
  );

  HandoverPacket copyWithChecklist(Map<String, bool> next) => HandoverPacket(
    reservationId: reservationId,
    listingId: listingId,
    buyerId: buyerId,
    agentId: agentId,
    documents: documents,
    checklist: {for (final id in kHandoverChecklistIds) id: next[id] == true},
    checkInScheduled: checkInScheduled,
    handoverSentAt: handoverSentAt,
    updatedAt: updatedAt,
  );

  HandoverPacket copyWithDocument(HandoverDocument document) =>
      HandoverPacket(
        reservationId: reservationId,
        listingId: listingId,
        buyerId: buyerId,
        agentId: agentId,
        documents: [
          for (final item in documents)
            if (item.id == document.id) document else item,
        ],
        checklist: checklist,
        checkInScheduled: checkInScheduled,
        handoverSentAt: handoverSentAt,
        updatedAt: updatedAt,
      );

  HandoverPacket copyWithCheckIn(bool scheduled) => HandoverPacket(
    reservationId: reservationId,
    listingId: listingId,
    buyerId: buyerId,
    agentId: agentId,
    documents: documents,
    checklist: checklist,
    checkInScheduled: scheduled,
    handoverSentAt: handoverSentAt,
    updatedAt: updatedAt,
  );

  HandoverPacket copyWithSentAt(String? sentAt) => HandoverPacket(
    reservationId: reservationId,
    listingId: listingId,
    buyerId: buyerId,
    agentId: agentId,
    documents: documents,
    checklist: checklist,
    checkInScheduled: checkInScheduled,
    handoverSentAt: sentAt,
    updatedAt: updatedAt,
  );

  int get readyCount => documents.where((doc) => doc.isReady).length;
  int get pendingCount => documents.length - readyCount;
  int get total => documents.length;
  bool get allReady => total > 0 && readyCount == total;

  bool taskDone(String id) => checklist[id] == true;

  int checklistDoneFor(List<({String id, String label})> items) =>
      items.where((item) => taskDone(item.id)).length;
}

class HandoverFile {
  const HandoverFile({
    required this.name,
    required this.mime,
    required this.bytes,
  });

  final String name, mime;
  final Uint8List bytes;
}
