class CobrokeSetting {
  const CobrokeSetting({
    required this.listingId,
    required this.isOpen,
    this.commissionPct = 3,
    this.partnerSplitPct = 50,
  });

  final String listingId;
  final bool isOpen;
  final double commissionPct;
  final int partnerSplitPct;

  factory CobrokeSetting.defaults(String listingId) =>
      CobrokeSetting(listingId: listingId, isOpen: false);

  static double _d(dynamic v, double fallback) {
    if (v is num) return v.toDouble();
    final parsed = double.tryParse('${v ?? ''}');
    return parsed ?? fallback;
  }

  static int _i(dynamic v, int fallback) {
    if (v is num) return v.toInt();
    final parsed = int.tryParse('${v ?? ''}');
    return parsed ?? fallback;
  }

  factory CobrokeSetting.fromRow(Map<String, dynamic> row) => CobrokeSetting(
    listingId: '${row['listing_id'] ?? ''}',
    isOpen: row['is_open'] == true,
    commissionPct: _d(row['commission_pct'], 3),
    partnerSplitPct: _i(row['partner_split_pct'], 50).clamp(1, 99),
  );

  int get advisorSplitPct => 100 - partnerSplitPct;

  String get splitRatioLabel => '$advisorSplitPct/$partnerSplitPct';

  String get commissionPctLabel {
    final rounded = commissionPct.roundToDouble();
    if (commissionPct == rounded) return '${rounded.toInt()}%';
    return '${commissionPct.toStringAsFixed(1)}%';
  }

  String get splitLineLabel =>
      '$commissionPctLabel total comm · $splitRatioLabel split';

  double commissionFor(num price) => price * commissionPct / 100;

  double advisorShareFor(num price) =>
      commissionFor(price) * advisorSplitPct / 100;

  double partnerShareFor(num price) =>
      commissionFor(price) * partnerSplitPct / 100;

  CobrokeSetting copyWith({
    bool? isOpen,
    double? commissionPct,
    int? partnerSplitPct,
  }) => CobrokeSetting(
    listingId: listingId,
    isOpen: isOpen ?? this.isOpen,
    commissionPct: commissionPct ?? this.commissionPct,
    partnerSplitPct: partnerSplitPct ?? this.partnerSplitPct,
  );
}

class CobrokeReferral {
  const CobrokeReferral({
    required this.id,
    required this.listingId,
    required this.partnerName,
    this.partnerPrc = '',
    this.partnerArea = '',
    required this.buyerName,
    this.buyerNote = '',
    this.status = 'visit_set',
    this.createdAt = '',
  });

  final String id, listingId, partnerName, partnerPrc, partnerArea;
  final String buyerName, buyerNote, status, createdAt;

  static String _s(dynamic v) => v is String ? v.trim() : '${v ?? ''}'.trim();

  factory CobrokeReferral.fromRow(Map<String, dynamic> row) => CobrokeReferral(
    id: _s(row['id']),
    listingId: _s(row['listing_id']),
    partnerName: _s(row['partner_name']),
    partnerPrc: _s(row['partner_prc']),
    partnerArea: _s(row['partner_area']),
    buyerName: _s(row['buyer_name']),
    buyerNote: _s(row['buyer_note']),
    status: _s(row['status']).isEmpty ? 'visit_set' : _s(row['status']),
    createdAt: _s(row['created_at']),
  );

  String get statusLabel => switch (status) {
    'visit_set' => 'Visit Set',
    'hold' => '₱20k Hold',
    'closed' => 'Closed',
    _ => status,
  };

  String get partnerLine {
    if (partnerPrc.isNotEmpty) return '$partnerName · PRC #$partnerPrc';
    if (partnerArea.isNotEmpty) return '$partnerName · $partnerArea';
    return partnerName;
  }

  String get buyerLine {
    if (buyerNote.isNotEmpty) return 'Referred buyer: $buyerName ($buyerNote)';
    return 'Referred buyer: $buyerName';
  }
}

class CobrokeState {
  const CobrokeState({
    this.settings = const {},
    this.referrals = const [],
  });

  static const empty = CobrokeState();

  final Map<String, CobrokeSetting> settings;
  final List<CobrokeReferral> referrals;

  CobrokeSetting settingFor(String listingId) =>
      settings[listingId] ?? CobrokeSetting.defaults(listingId);

  CobrokeSetting? settingOrNull(String listingId) => settings[listingId];

  CobrokeState withSetting(CobrokeSetting setting) => CobrokeState(
    settings: {...settings, setting.listingId: setting},
    referrals: referrals,
  );

  int get openListingCount =>
      settings.values.where((setting) => setting.isOpen).length;
}

class DailyListingViews {
  const DailyListingViews({required this.date, required this.views});

  final String date;
  final int views;

  static int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

  factory DailyListingViews.fromRow(Map<String, dynamic> row) =>
      DailyListingViews(
        date: '${row['date'] ?? ''}',
        views: _i(row['views']),
      );
}

class ListingAnalytics {
  const ListingAnalytics({
    required this.listingId,
    required this.title,
    required this.city,
    this.barangay,
    this.status = '',
    this.price,
    this.areaSqm = 0,
    this.pricePerSqm,
    this.views = 0,
    this.impressions = 0,
    this.previousViews = 0,
    this.saves = 0,
    this.inquiries = 0,
    this.offers = 0,
    this.visits = 0,
    this.dailyViews = const [],
    this.areaBasis,
    this.areaAvgPricePerSqm,
    this.areaSampleSize = 0,
  });

  final String listingId, title, city, status;
  final String? barangay, areaBasis;
  final int? price;
  final double areaSqm;
  final double? pricePerSqm;
  final int views, impressions, previousViews;
  final int saves, inquiries, offers, visits;
  final List<DailyListingViews> dailyViews;
  final double? areaAvgPricePerSqm;
  final int areaSampleSize;

  static String _s(dynamic v) => v is String ? v : '${v ?? ''}';

  static String? _ns(dynamic v) {
    final text = _s(v).trim();
    return text.isEmpty ? null : text;
  }

  static int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

  static int? _ni(dynamic v) =>
      v == null ? null : (v is num ? v.toInt() : int.tryParse('$v'));

  static double _d(dynamic v) =>
      v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

  static double? _nd(dynamic v) =>
      v == null ? null : (v is num ? v.toDouble() : double.tryParse('$v'));

  factory ListingAnalytics.fromRow(Map<String, dynamic> row) {
    final rawDaily = row['daily_views'];
    final daily = rawDaily is List
        ? rawDaily
              .whereType<Map>()
              .map(
                (item) =>
                    DailyListingViews.fromRow(Map<String, dynamic>.from(item)),
              )
              .toList()
        : const <DailyListingViews>[];
    final price = _ni(row['price']);
    final area = _d(row['area_sqm']);
    var perSqm = _nd(row['price_per_sqm']);
    if (perSqm == null && price != null && price > 0 && area > 0) {
      perSqm = price / area;
    }
    return ListingAnalytics(
      listingId: _s(row['listing_id']),
      title: _s(row['title']),
      city: _s(row['city']),
      barangay: _ns(row['barangay']),
      status: _s(row['status']),
      price: price,
      areaSqm: area,
      pricePerSqm: perSqm,
      views: _i(row['views']),
      impressions: _i(row['impressions']),
      previousViews: _i(row['previous_views']),
      saves: _i(row['saves']),
      inquiries: _i(row['inquiries']),
      offers: _i(row['offers']),
      visits: _i(row['visits']),
      dailyViews: daily,
      areaBasis: _ns(row['area_basis']),
      areaAvgPricePerSqm: _nd(row['area_avg_price_per_sqm']),
      areaSampleSize: _i(row['area_sample_size']),
    );
  }

  double? get effectivePricePerSqm {
    if (pricePerSqm != null && pricePerSqm! > 0) return pricePerSqm;
    if (price != null && price! > 0 && areaSqm > 0) return price! / areaSqm;
    return null;
  }

  int get contacts => inquiries + offers;

  double? get saveRate => views > 0 ? saves / views * 100 : null;

  int get dailyMax {
    var max = 0;
    for (final day in dailyViews) {
      if (day.views > max) max = day.views;
    }
    return max;
  }

  String get trendLabel {
    if (views == 0 && previousViews == 0) return 'No views yet';
    if (previousViews == 0) return 'New vs last wk';
    final pct = ((views - previousViews) / previousViews * 100).round();
    return '${pct >= 0 ? '+' : ''}$pct% vs last wk';
  }

  static ListingAnalytics aggregateAll(List<ListingAnalytics> items) {
    if (items.isEmpty) {
      return const ListingAnalytics(
        listingId: 'all',
        title: 'All lots',
        city: '',
      );
    }
    var views = 0;
    var impressions = 0;
    var previousViews = 0;
    var saves = 0;
    var inquiries = 0;
    var offers = 0;
    var visits = 0;
    var areaSqm = 0.0;
    var ownRateArea = 0.0;
    var ownRateWeighted = 0.0;
    var benchWeighted = 0.0;
    var benchSample = 0;
    final byDate = <String, int>{};
    final cities = <String>{};

    for (final item in items) {
      views += item.views;
      impressions += item.impressions;
      previousViews += item.previousViews;
      saves += item.saves;
      inquiries += item.inquiries;
      offers += item.offers;
      visits += item.visits;
      areaSqm += item.areaSqm;
      if (item.city.trim().isNotEmpty) cities.add(item.city.trim());
      final own = item.effectivePricePerSqm;
      if (own != null && item.areaSqm > 0) {
        ownRateWeighted += own * item.areaSqm;
        ownRateArea += item.areaSqm;
      }
      final avg = item.areaAvgPricePerSqm;
      if (avg != null && avg > 0 && item.areaSampleSize > 0) {
        benchWeighted += avg * item.areaSampleSize;
        benchSample += item.areaSampleSize;
      }
      for (final day in item.dailyViews) {
        byDate[day.date] = (byDate[day.date] ?? 0) + day.views;
      }
    }

    final dates = byDate.keys.toList()..sort();
    return ListingAnalytics(
      listingId: 'all',
      title: 'All lots',
      city: cities.length == 1 ? cities.first : '',
      status: 'all',
      areaSqm: areaSqm,
      pricePerSqm: ownRateArea > 0 ? ownRateWeighted / ownRateArea : null,
      views: views,
      impressions: impressions,
      previousViews: previousViews,
      saves: saves,
      inquiries: inquiries,
      offers: offers,
      visits: visits,
      dailyViews: [
        for (final date in dates)
          DailyListingViews(date: date, views: byDate[date] ?? 0),
      ],
      areaBasis: benchSample > 0 ? 'all' : null,
      areaAvgPricePerSqm: benchSample > 0 ? benchWeighted / benchSample : null,
      areaSampleSize: benchSample,
    );
  }
}

class ListingAnalyticsReport {
  const ListingAnalyticsReport({
    required this.days,
    required this.listings,
    this.generatedAt,
  });

  final int days;
  final String? generatedAt;
  final List<ListingAnalytics> listings;

  factory ListingAnalyticsReport.empty({int days = 7}) =>
      ListingAnalyticsReport(days: days, listings: const []);

  factory ListingAnalyticsReport.fromJson(Map<String, dynamic> json) {
    final rawListings = json['listings'];
    final listings = rawListings is List
        ? rawListings
              .whereType<Map>()
              .map(
                (item) =>
                    ListingAnalytics.fromRow(Map<String, dynamic>.from(item)),
              )
              .toList()
        : const <ListingAnalytics>[];
    final days = json['days'] is num
        ? (json['days'] as num).toInt()
        : int.tryParse('${json['days'] ?? ''}') ?? 7;
    return ListingAnalyticsReport(
      days: days < 1 ? 7 : days,
      generatedAt: json['generated_at']?.toString(),
      listings: listings,
    );
  }

  ListingAnalytics? listingFor(String id) {
    for (final item in listings) {
      if (item.listingId == id) return item;
    }
    return null;
  }

  ListingAnalytics aggregateAll() => ListingAnalytics.aggregateAll(listings);
}
