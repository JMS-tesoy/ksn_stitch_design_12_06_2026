import 'dart:convert';

import 'package:share_plus/share_plus.dart';

import '../models/listing.dart';

String toIcsDate(DateTime value) {
  final d = value.toUtc();
  String p(int n, [int width = 2]) => n.toString().padLeft(width, '0');
  return '${p(d.year, 4)}${p(d.month)}${p(d.day)}T'
      '${p(d.hour)}${p(d.minute)}${p(d.second)}Z';
}

/// Treats the visit's date/time as Asia/Manila (UTC+8) wall-clock time.
DateTime manilaToUtc(String dateKey, String time) {
  final dp = dateKey.split('-').map((p) => int.tryParse(p) ?? 0).toList();
  final tp = time.split(':').map((p) => int.tryParse(p) ?? 0).toList();
  int at(List<int> parts, int i) => i < parts.length ? parts[i] : 0;
  final year = at(dp, 0) == 0 ? 1970 : at(dp, 0);
  final month = at(dp, 1) == 0 ? 1 : at(dp, 1);
  final day = at(dp, 2) == 0 ? 1 : at(dp, 2);
  return DateTime.utc(year, month, day, at(tp, 0) - 8, at(tp, 1));
}

String escapeIcs(String value) => value
    .replaceAll('\\', '\\\\')
    .replaceAll('\n', '\\n')
    .replaceAll(',', '\\,')
    .replaceAll(';', '\\;');

String visitInviteFilename(String reference) {
  final safe = reference.replaceAll(RegExp('[^a-zA-Z0-9-]'), '-').toLowerCase();
  return 'ksn-viewing-$safe.ics';
}

String buildVisitInvite(Listing listing, Viewing viewing, {DateTime? now}) {
  final start = manilaToUtc(viewing.dateKey, viewing.time);
  final end = start.add(const Duration(hours: 1));
  final description = [
    viewing.isLiveVideo
        ? 'A private live video walk arranged through the KSN advisory desk.'
        : 'A private land visit arranged through the KSN advisory desk.',
    'Format: ${visitFormatLabel(viewing.visitFormat)}',
    if (viewing.localRepresentative.trim().isNotEmpty)
      'Local representative: ${viewing.localRepresentative.trim()}',
    'Reference: ${viewing.reference}',
    '',
    'Invite from KSN Property Finder.',
  ].join('\n');
  final location = [
    listing.barangay,
    listing.city,
    listing.province,
  ].where((part) => part != null && part.trim().isNotEmpty).join(', ');
  final lines = [
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//KSN Property Finder//Visit Planner//EN',
    'CALSCALE:GREGORIAN',
    'METHOD:PUBLISH',
    'BEGIN:VEVENT',
    'UID:${viewing.reference}@ksnland.ph',
    'DTSTAMP:${toIcsDate(now ?? DateTime.now())}',
    'DTSTART:${toIcsDate(start)}',
    'DTEND:${toIcsDate(end)}',
    'SUMMARY:${escapeIcs('Land visit — ${listing.title}')}',
    'DESCRIPTION:${escapeIcs(description)}',
    'LOCATION:${escapeIcs(location)}',
    'STATUS:${viewing.status == 'confirmed' ? 'CONFIRMED' : 'TENTATIVE'}',
    'END:VEVENT',
    'END:VCALENDAR',
  ];
  return lines.join('\r\n');
}

Future<void> shareVisitInvite(Listing listing, Viewing viewing) {
  final filename = visitInviteFilename(viewing.reference);
  final bytes = utf8.encode(buildVisitInvite(listing, viewing));
  return SharePlus.instance.share(
    ShareParams(
      files: [XFile.fromData(bytes, mimeType: 'text/calendar', name: filename)],
      fileNameOverrides: [filename],
      subject: 'Land visit — ${listing.title}',
    ),
  );
}
