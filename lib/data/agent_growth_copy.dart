import 'package:intl/intl.dart';

import '../models/agent_growth.dart';
import '../models/listing.dart';

const String kPublicSiteBaseUrl = 'https://ksn.tesoy.online';

const String kCobrokeMaskedNotice =
    'Owner contact & exact TCT number masked until buyer registration & viewing slot are confirmed.';

const String kAnalyticsBoostInsight =
    'Boosted listings appear with Featured placement in search. Manage boosts under Boosts.';

final NumberFormat _countFormat = NumberFormat.decimalPattern('en_PH');

String formatGrowthCount(int value) => _countFormat.format(value);

String _peso(num value) => '₱${_countFormat.format(value.round())}';

String _area(num value) => '${_countFormat.format(value.round())} sqm';

String _shortPeso(num value) {
  final abs = value.abs();
  if (abs >= 1000000) {
    final m = value / 1000000;
    final text = m == m.roundToDouble()
        ? m.toStringAsFixed(0)
        : m.toStringAsFixed(1);
    return '₱${text}M';
  }
  if (abs >= 1000) {
    final k = value / 1000;
    final text = k == k.roundToDouble()
        ? k.toStringAsFixed(0)
        : k.toStringAsFixed(1);
    return '₱${text}k';
  }
  return '₱${value.round()}';
}

String growthListingPrice(Listing listing) =>
    listing.hasPrice ? _peso(listing.price!) : 'Price on request';

String listingPublicUrl(Listing listing) {
  final slug = listing.slug.trim();
  final key = slug.isNotEmpty ? slug : listing.id.trim();
  return '$kPublicSiteBaseUrl/listings/$key';
}

/// Location without the `Brgy.` prefix, e.g. `Bunga, Dauin`.
String bareLocation(Listing listing) {
  final line = listing.locationLine.trim();
  return line.startsWith('Brgy. ') ? line.substring(6) : line;
}

String flyerLocationLine(Listing listing) {
  final base = bareLocation(listing);
  final province = listing.province.trim();
  if (province.isEmpty) return base;
  if (base.toLowerCase().contains(province.toLowerCase())) return base;
  return '$base, $province';
}

List<String> flyerMetaParts(Listing listing) {
  final parts = <String>[];
  void add(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return;
    if (parts.any((part) => part.toLowerCase() == text.toLowerCase())) return;
    parts.add(text);
  }

  add(listing.roadAccess);
  if (listing.floodFreeElevated) add('Flood-free');
  add(listing.utilities);
  add(listing.terrain);
  add(listing.view);
  return parts;
}

String flyerMetaLine(Listing listing) {
  final parts = flyerMetaParts(listing);
  if (parts.isNotEmpty) return parts.join(' · ');
  return listing.isVerified
      ? 'Verified listing on KSN'
      : 'Details available on request';
}

String flyerChipLabel(Listing listing) =>
    '${_area(listing.areaSqm)} ${listing.cityShort}';

String analyticsChipLabel(ListingAnalytics analytics) =>
    '${_area(analytics.areaSqm)} ${analytics.city.replaceAll(' City', '').trim()}';

String flyerSpecLine(Listing listing) =>
    '${growthListingPrice(listing)} · ${_area(listing.areaSqm)}';

String flyerTitlePill(Listing listing) {
  final label = listing.titleLabel.trim();
  final safeLabel = label.isEmpty ? listing.propertyType.trim() : label;
  if (safeLabel.isEmpty) return listing.isVerified ? 'Verified' : 'Listing';
  return listing.isVerified ? 'Verified $safeLabel' : safeLabel;
}

String _sentence(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return '';
  return '${trimmed[0].toUpperCase()}${trimmed.substring(1)}';
}

String flyerPostText(Listing listing) {
  final location = bareLocation(listing);
  final price = growthListingPrice(listing);
  final headline =
      'FOR SALE: ${_area(listing.areaSqm)} ${listing.titleLabel} in $location ($price).';
  final parts = flyerMetaParts(listing);
  final details = parts.isEmpty ? '' : ' ${_sentence(parts.join(', '))}.';
  final hasTitle = (listing.titleStatus?.trim() ?? '').isNotEmpty;
  final cta = hasTitle
      ? 'DM for TCT summary & site viewing!'
      : 'DM for lot details & site viewing!';
  return '$headline$details $cta';
}

String cobrokeBriefTitle(Listing listing) {
  final type = listing.propertyType.trim();
  return '${_area(listing.areaSqm)} ${type.isEmpty ? listing.title.trim() : type}';
}

String cobrokeBriefPriceLine(Listing listing) {
  final price = growthListingPrice(listing);
  final status = listing.titleStatus?.trim() ?? '';
  return status.isEmpty ? price : '$price ($status)';
}

String cobrokeBriefShareLine(CobrokeSetting setting, Listing listing) {
  final base = setting.splitLineLabel;
  final price = listing.price;
  if (price == null || price <= 0) return base;
  final advisor = _peso(setting.advisorShareFor(price));
  final partner = _peso(setting.partnerShareFor(price));
  return '$base · $advisor advisor / $partner partner';
}

String cobrokeBriefText(Listing listing, CobrokeSetting setting) {
  final lines = <String>[
    'PRC-Safe Co-Broke Brief',
    listing.title.trim().isEmpty ? listing.id : listing.title.trim(),
    flyerLocationLine(listing),
    '${cobrokeBriefTitle(listing)} · ${cobrokeBriefPriceLine(listing)}',
    cobrokeBriefShareLine(setting, listing),
    kCobrokeMaskedNotice,
  ];
  return lines.where((line) => line.trim().isNotEmpty).join('\n');
}

String cobrokeReferralSplitLine(
  CobrokeReferral referral,
  Listing? listing,
  CobrokeSetting setting,
) {
  final head = listing == null
      ? referral.listingId
      : '${_area(listing.areaSqm)} ${listing.cityShort}';
  final ratio = '$head · ${setting.splitRatioLabel}';
  final price = listing?.price;
  if (price == null || price <= 0) return ratio;
  return '$ratio (${_shortPeso(setting.partnerShareFor(price))} each)';
}

String analyticsBenchmarkLabel(String? basis) => switch (basis) {
  'barangay' => 'Barangay avg',
  'city' => 'City avg',
  'all' => 'Area avg',
  _ => 'Area avg',
};

String _basesLabel(String? basis) => switch (basis) {
  'barangay' => 'barangay',
  'city' => 'city',
  'all' => 'area',
  _ => 'area',
};

String analyticsPricingTip(ListingAnalytics analytics) {
  final own = analytics.effectivePricePerSqm;
  final average = analytics.areaAvgPricePerSqm;
  if (own == null || own <= 0) {
    return 'Add an asking price and lot area to compare your price per sqm with active listings.';
  }
  if (average == null || average <= 0 || analytics.areaSampleSize <= 0) {
    return 'Not enough active comparable listings nearby yet to benchmark this price per sqm.';
  }
  final diff = ((own - average) / average * 100).round();
  final basis = _basesLabel(analytics.areaBasis);
  if (diff.abs() <= 2) {
    return 'Your price is within 2% of comparable active $basis listings.';
  }
  if (diff > 0) {
    return 'Your price is $diff% above comparable active $basis listings.';
  }
  return 'Your price is ${diff.abs()}% below comparable active $basis listings.';
}
