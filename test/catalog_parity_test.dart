import 'package:flutter_test/flutter_test.dart';
import 'package:ksn_stitch_design_12_06_2026/config/supabase_config.dart';
import 'package:ksn_stitch_design_12_06_2026/data/geo.dart';
import 'package:ksn_stitch_design_12_06_2026/data/listing_filters.dart';
import 'package:ksn_stitch_design_12_06_2026/data/schedule.dart';
import 'package:ksn_stitch_design_12_06_2026/models/listing.dart';

import 'support/fake_repositories.dart';

void main() {
  group('filters and sort (web parity)', () {
    final listings = [
      testListing(
        id: 'a',
        title: 'Seaside residential lot',
        city: 'Dauin',
        barangay: 'Bunga',
        propertyType: 'Residential Lot',
        price: 3000000,
        areaSqm: 1200,
        listedAt: '2026-12-01T00:00:00Z',
      ),
      testListing(
        id: 'b',
        title: 'Orchard agricultural parcel',
        city: 'Bacong',
        barangay: 'West Poblacion',
        propertyType: 'Agricultural Land',
        price: 6000000,
        areaSqm: 5000,
        listedAt: '2026-12-10T00:00:00Z',
      ),
      testListing(
        id: 'c',
        title: 'Price on request corner lot',
        city: 'Dauin',
        barangay: 'Bunga',
        propertyType: 'Residential Lot',
        price: null,
        areaSqm: 800,
      ),
    ];

    test('query matches title, city, barangay, type and description', () {
      List<String> ids(String q) => applyListingFilters(
        listings,
        ListingFilters(query: q),
        ListingSort.newest,
      ).map((l) => l.id).toList();

      expect(ids('ORCHARD'), ['b']);
      expect(ids('bunga'), ['a', 'c']);
      expect(ids('agricultural'), ['b']);
      expect(ids('national road').toSet(), {'a', 'b', 'c'});
      expect(ids('nothing-like-this'), isEmpty);
    });

    test('city and type filters combine', () {
      final result = applyListingFilters(
        listings,
        const ListingFilters(cities: {'Dauin'}, types: {'Residential Lot'}),
        ListingSort.newest,
      );
      expect(result.map((l) => l.id), ['a', 'c']);
    });

    test('max price excludes only priced listings above the cap', () {
      final result = applyListingFilters(
        listings,
        const ListingFilters(maxPrice: 4000000),
        ListingSort.newest,
      );
      expect(result.map((l) => l.id).toSet(), {'a', 'c'});
    });

    test('minimum area keeps listings at or above the threshold', () {
      final result = applyListingFilters(
        listings,
        const ListingFilters(minArea: 1200),
        ListingSort.areaDesc,
      );
      expect(result.map((l) => l.id), ['b', 'a']);
    });

    test('sorts by newest, price and area with unpriced lots last', () {
      expect(
        applyListingFilters(
          listings,
          const ListingFilters(),
          ListingSort.newest,
        ).map((l) => l.id),
        ['b', 'a', 'c'],
      );
      expect(
        applyListingFilters(
          listings,
          const ListingFilters(),
          ListingSort.priceAsc,
        ).map((l) => l.id),
        ['a', 'b', 'c'],
      );
      expect(
        applyListingFilters(
          listings,
          const ListingFilters(),
          ListingSort.priceDesc,
        ).map((l) => l.id),
        ['b', 'a', 'c'],
      );
      expect(
        applyListingFilters(
          listings,
          const ListingFilters(),
          ListingSort.areaDesc,
        ).map((l) => l.id),
        ['b', 'a', 'c'],
      );
    });

    test('filter metadata mirrors the web option lists', () {
      expect(kMinPrice, 1000000);
      expect(kMaxPrice, 20000000);
      expect(kAreaOptions.first.label, 'Any');
      expect(kAreaOptions.map((o) => o.value), [0, 500, 1000, 2500, 5000]);
      expect(ListingSort.parse('price-desc'), ListingSort.priceDesc);
      expect(ListingSort.parse('unknown'), ListingSort.newest);
      const filters = ListingFilters(
        query: 'x',
        cities: {'Dauin'},
        types: {'Vacant Land'},
        maxPrice: 5000000,
        minArea: 500,
      );
      expect(filters.isEmpty, isFalse);
      expect(filters.activeCount, 5);
      expect(filters.cleared.isEmpty, isTrue);
      expect(cityCount('Dauin', listings), 2);
      expect(typeCount('Residential Lot', listings), 2);
    });
  });

  group('schedule rules (web parity)', () {
    final now = DateTime(2026, 12, 23, 15, 30); // Wednesday

    test('time slots match the web list', () {
      expect(kTimeSlots.map((s) => s.value), [
        '09:00',
        '10:30',
        '13:30',
        '15:00',
        '16:30',
      ]);
      expect(kTimeSlots.map((s) => s.label), [
        '9:00 AM',
        '10:30 AM',
        '1:30 PM',
        '3:00 PM',
        '4:30 PM',
      ]);
      expect(kBookingWindowDays, 75);
    });

    test('booking window starts tomorrow and spans 75 days', () {
      final min = minBookableDate(now);
      final max = maxBookableDate(now);
      expect(toDateKey(min), '2026-12-24');
      expect(toDateKey(max), '2027-03-08');
      expect(isBookableDay(DateTime(2026, 12, 23), now: now), isFalse);
      expect(isBookableDay(DateTime(2026, 12, 24), now: now), isTrue);
      expect(isBookableDay(DateTime(2027, 3, 8), now: now), isTrue);
      expect(isBookableDay(DateTime(2027, 3, 9), now: now), isFalse);
    });

    test('Sundays are closed even inside the window', () {
      expect(isSunday(DateTime(2026, 12, 27)), isTrue);
      expect(isBookableDay(DateTime(2026, 12, 27), now: now), isFalse);
    });

    test('formatters match the web labels', () {
      expect(formatViewingTime('09:00'), '9:00 AM');
      expect(formatViewingTime('13:30'), '1:30 PM');
      expect(formatViewingTime('15:00'), '3:00 PM');
      expect(formatViewingTime('16:30'), '4:30 PM');
      expect(formatViewingTime('11:15'), '11:15 AM');
      expect(formatViewingDate('2027-01-06'), 'Wed, Jan 6, 2027');
      expect(formatVisitWhen('2027-01-06', '10:30'), 'Wed, Jan 6 · 10:30 AM');
      expect(relativeDayLabel('2026-12-23', now: now), 'Today');
      expect(relativeDayLabel('2026-12-24', now: now), 'Tomorrow');
      expect(relativeDayLabel('2026-12-22', now: now), 'Yesterday');
      expect(relativeDayLabel('2026-12-26', now: now), 'In 3 days');
      expect(parseDateKey('bad'), isNull);
      expect(toDateKey(parseDateKey('2027-01-06')!), '2027-01-06');
    });
  });

  group('models and photo URLs', () {
    test('Listing.fromRow applies defaults for sparse rows', () {
      final listing = Listing.fromRow({
        'id': 'KSN-DB1',
        'title': 'Dauin beach lot',
        'city': 'Dauin City',
        'province': 'Negros Oriental',
        'property_type': 'Coastal Land',
        'area_sqm': 1500,
      });
      expect(listing.status, 'active');
      expect(listing.price, isNull);
      expect(listing.hasPrice, isFalse);
      expect(listing.effectivePricePerSqm, isNull);
      expect(listing.verificationStatus, 'needs_verification');
      expect(listing.isVerified, isFalse);
      expect(listing.locationLine, 'Dauin City');
      expect(listing.cityShort, 'Dauin');
      expect(listing.amenities.isEmpty, isTrue);
    });

    test('Listing derives price per sqm and maps amenities', () {
      final listing = Listing.fromRow({
        'id': 'KSN01',
        'title': 'Bunga lot',
        'city': 'Dauin',
        'barangay': 'Bunga',
        'province': 'Negros Oriental',
        'property_type': 'Residential Lot',
        'price': 2500000,
        'area_sqm': 1000,
        'verification_status': 'verified',
        'latitude': 9.19,
        'longitude': 123.22,
        'images': ['/images/listings/ksn01.jpg'],
        'amenities': {
          'existing': ['Barangay water'],
          'advertisedOrUnconfirmed': ['Fiber internet'],
          'planned': ['Cement road'],
        },
      });
      expect(listing.hasPrice, isTrue);
      expect(listing.effectivePricePerSqm, 2500);
      expect(listing.isVerified, isTrue);
      expect(listing.locationLine, 'Brgy. Bunga, Dauin');
      expect(listing.coverPath, '/images/listings/ksn01.jpg');
      expect(listing.amenities.existing, ['Barangay water']);
      expect(listing.amenities.advertisedOrUnconfirmed, ['Fiber internet']);
      expect(listing.amenities.planned, ['Cement road']);
    });

    test('InquiryThread.fromRows derives read counts and message sides', () {
      final thread = InquiryThread.fromRows(
        {
          'id': 't1',
          'listing_id': 'KSN01',
          'buyer_id': 'buyer-1',
          'agent_id': 'agent-1',
          'created_at': '2026-12-20T01:00:00Z',
          'buyer_last_read_at': '2026-12-20T01:04:00Z',
        },
        [
          {
            'id': 'm2',
            'sender_id': 'agent-1',
            'body': 'Second reply',
            'created_at': '2026-12-20T01:06:00Z',
          },
          {
            'id': 'm1',
            'sender_id': 'buyer-1',
            'body': 'First question',
            'created_at': '2026-12-20T01:02:00Z',
          },
          {
            'id': 'm3',
            'sender_id': 'nonce',
            'body': 'Hello',
            'created_at': '2026-12-20T01:01:00Z',
          },
        ],
      );
      expect(thread.messages.map((m) => m.id), ['m3', 'm1', 'm2']);
      expect(thread.messages.first.fromBuyer, isFalse);
      expect(thread.messages[1].fromBuyer, isTrue);
      expect(thread.lastMessage?.body, 'Second reply');
      // One advisor message after the buyer's last read marker.
      expect(thread.unread, 1);
      // Buyer messages all count as unread for the advisor (no marker).
      expect(thread.advisorUnread, 1);
    });

    test('Viewing status getters and scheduledAt', () {
      final v = Viewing.fromRow({
        'id': 'v1',
        'reference': 'KSN-V-1',
        'listing_id': 'KSN01',
        'buyer_id': 'buyer-1',
        'agent_id': 'agent-1',
        'date_key': '2027-01-06',
        'time_slot': '14:30',
        'status': 'confirmed',
        'contact_name': 'Maria',
        'contact_email': 'maria@example.com',
        'contact_phone': '+63',
        'note': '',
        'created_at': '2026-12-20T01:00:00Z',
      });
      expect(v.isConfirmed, isTrue);
      expect(v.isActive, isTrue);
      expect(v.isCancelled, isFalse);
      expect(v.scheduledAt, DateTime(2027, 1, 6, 14, 30));
    });

    test('AppNotification parses read state and defaults type', () {
      final unread = AppNotification.fromRow({
        'id': 'n1',
        'title': 'Visit confirmed',
        'body': 'Your visit is confirmed.',
        'created_at': '2026-12-20T01:00:00Z',
      });
      expect(unread.read, isFalse);
      expect(unread.type, 'system');
      expect(unread.href, isNull);
      expect(unread.copyWith(read: true).read, isTrue);
    });

    test('listingPhotoUrl passes through absolute URLs and empty values', () {
      expect(SupabaseConfig.listingPhotoUrl(''), '');
      expect(
        SupabaseConfig.listingPhotoUrl('https://cdn.example.com/a.jpg'),
        'https://cdn.example.com/a.jpg',
      );
    });
  });

  group('geo resolver (web parity)', () {
    test('exact coordinates win over town approximations', () {
      final point = resolveListingPoint(
        testListing(latitude: 9.2, longitude: 123.3),
      );
      expect(point.precision, PointPrecision.exact);
      expect(point.lat, 9.2);
      expect(point.lng, 123.3);
      expect(point.label, 'Exact location supplied for this parcel');
    });

    test('known barangay resolves near its barangay center', () {
      final point = resolveListingPoint(
        testListing(id: 'KSN01', city: 'Dauin', barangay: 'Bunga'),
      );
      final center = kBarangayCenters['Dauin']!['Bunga']!;
      expect(point.precision, PointPrecision.barangay);
      expect(point.label, 'Approximate — Bunga area, Dauin');
      expect((point.lat - center.lat).abs(), lessThan(0.02));
      expect((point.lng - center.lng).abs(), lessThan(0.02));
    });

    test('unknown barangay falls back to the town center', () {
      final point = resolveListingPoint(
        testListing(id: 'x', city: 'Bacong', barangay: 'Unknown'),
      );
      expect(point.precision, PointPrecision.town);
      expect(point.label, 'Approximate — Unknown area shown near Bacong town');
    });

    test('unknown city falls back to the service area label', () {
      final point = resolveListingPoint(
        testListing(id: 'x', city: 'Silay', barangay: null),
      );
      expect(point.precision, PointPrecision.town);
      expect(point.label, 'Approximate — Negros Oriental');
    });

    test('resolution is deterministic and bounds include padding', () {
      final listing = testListing(id: 'KSN02', city: 'Bacong', barangay: null);
      final a = resolveListingPoint(listing);
      final b = resolveListingPoint(listing);
      expect(a.lat, b.lat);
      expect(a.lng, b.lng);
      final bounds = boundsForPoints([a]);
      expect(bounds.contains(a), isTrue);
      expect(a.label, 'Approximate — Bacong town area');
      final towns = townCentersFor([
        listing,
        testListing(id: 'other', city: 'Bacong', barangay: null),
        testListing(id: 'third', city: 'Dauin', barangay: null),
      ]);
      expect(towns.map((t) => t.city), ['Bacong', 'Dauin']);
    });
  });
}
