import 'package:flutter_test/flutter_test.dart';
import 'package:ksn_stitch_design_12_06_2026/data/visit_invite.dart';

import 'support/fake_repositories.dart';

void main() {
  group('manilaToUtc', () {
    test('converts Manila wall-clock time to UTC', () {
      expect(
        manilaToUtc('2026-12-31', '09:30'),
        DateTime.utc(2026, 12, 31, 1, 30),
      );
    });

    test('wraps to the previous UTC day for early morning visits', () {
      expect(
        manilaToUtc('2027-01-01', '07:00'),
        DateTime.utc(2026, 12, 31, 23, 0),
      );
    });
  });

  test('toIcsDate formats UTC timestamps', () {
    expect(toIcsDate(DateTime.utc(2026, 1, 2, 3, 4, 5)), '20260102T030405Z');
  });

  test('escapeIcs escapes backslashes, newlines, commas and semicolons', () {
    expect(escapeIcs('a\\b\nc,d;e'), 'a\\\\b\\nc\\,d\\;e');
  });

  test('visitInviteFilename keeps it filesystem safe', () {
    expect(visitInviteFilename('KSN-V-1'), 'ksn-viewing-ksn-v-1.ics');
    expect(visitInviteFilename('KSN/V 12'), 'ksn-viewing-ksn-v-12.ics');
  });

  group('buildVisitInvite', () {
    test(
      'emits a confirmed one-hour event in Manila time converted to UTC',
      () {
        final invite = buildVisitInvite(
          testListing(
            title: 'Bunga, coastal; lot\nwith \\ marker',
            barangay: 'Bunga',
            city: 'Dauin',
            province: 'Negros Oriental',
          ),
          testViewing(
            reference: 'KSN-V-1',
            dateKey: '2027-01-06',
            time: '09:00',
            status: 'confirmed',
          ),
          now: DateTime.utc(2026, 12, 29, 10, 0, 0),
        );

        expect(invite, contains('UID:KSN-V-1@ksnland.ph'));
        expect(invite, contains('DTSTAMP:20261229T100000Z'));
        expect(invite, contains('DTSTART:20270106T010000Z'));
        expect(invite, contains('DTEND:20270106T020000Z'));
        expect(invite, contains('STATUS:CONFIRMED'));
        expect(
          invite,
          contains(
            'SUMMARY:Land visit — Bunga\\, coastal\\; lot\\nwith \\\\ marker',
          ),
        );
        expect(invite, contains('Reference: KSN-V-1'));
        expect(invite, contains('LOCATION:Bunga\\, Dauin\\, Negros Oriental'));
        expect(invite, endsWith('END:VCALENDAR'));
        expect(invite.contains('\r\n'), isTrue);
        expect(invite.replaceAll('\r\n', '').contains('\n'), isFalse);
      },
    );

    test('requested visits are tentative and missing parts are skipped', () {
      final invite = buildVisitInvite(
        testListing(barangay: null, city: 'Dauin', province: 'Negros Oriental'),
        testViewing(reference: 'KSN-V-2', status: 'requested'),
        now: DateTime.utc(2026, 12, 29, 10, 0, 0),
      );

      expect(invite, contains('STATUS:TENTATIVE'));
      expect(invite, contains('LOCATION:Dauin\\, Negros Oriental'));
    });

    test('includes visit format and authorized local representative', () {
      final invite = buildVisitInvite(
        testListing(),
        testViewing(
          reference: 'KSN-V-3',
          visitFormat: 'in_person',
          localRepresentative: 'Maria Santos (Sister) · +63 917 555 0199',
        ),
        now: DateTime.utc(2026, 12, 29, 10, 0, 0),
      );

      expect(invite, contains('Format: In-person'));
      expect(
        invite,
        contains(
          'Local representative: Maria Santos (Sister) · +63 917 555 0199',
        ),
      );
    });

    test('live video walks use walk-specific copy', () {
      final invite = buildVisitInvite(
        testListing(),
        testViewing(reference: 'KSN-V-4', visitFormat: 'live_video'),
        now: DateTime.utc(2026, 12, 29, 10, 0, 0),
      );

      expect(invite, contains('A private live video walk arranged'));
      expect(invite, contains('Format: Live video walk'));
      expect(invite, isNot(contains('Local representative:')));
    });
  });
}
