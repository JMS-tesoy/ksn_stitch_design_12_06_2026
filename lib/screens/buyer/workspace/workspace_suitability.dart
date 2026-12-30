import '../../../models/listing.dart';
import '../../../models/workspace.dart';
import '../../../widgets/ksn_widgets.dart';

class WorkspaceSuitabilityItem {
  const WorkspaceSuitabilityItem({
    required this.id,
    required this.label,
    required this.detail,
  });

  final String id, label, detail;
}

class WorkspaceSuitabilityResult {
  const WorkspaceSuitabilityResult({
    required this.matched,
    required this.unmatched,
    required this.unknown,
  });

  final List<WorkspaceSuitabilityItem> matched, unmatched, unknown;

  int get total => matched.length + unmatched.length + unknown.length;
  int get matchCount => matched.length;
}

String _text(String? value) => value?.trim() ?? '';

String _locationLabel(Listing listing) => [
  if (_text(listing.barangay).isNotEmpty) 'Brgy. ${_text(listing.barangay)}',
  if (_text(listing.city).isNotEmpty) _text(listing.city),
  if (_text(listing.province).isNotEmpty) _text(listing.province),
].join(', ');

PropertyPurpose? _purposeForType(String propertyType) {
  final value = propertyType.toLowerCase();
  if (value.contains('agri') || value.contains('farm')) {
    return PropertyPurpose.agricultural;
  }
  if (value.contains('commercial') || value.contains('industrial')) {
    return PropertyPurpose.commercial;
  }
  if (value.contains('coastal') ||
      value.contains('beach') ||
      value.contains('vacation') ||
      value.contains('resort')) {
    return PropertyPurpose.coastal;
  }
  if (value.contains('residential') ||
      value.contains('house') ||
      value.contains('home')) {
    return PropertyPurpose.residential;
  }
  return null;
}

bool _budgetMatches(BudgetRangePreference range, int price) => switch (range) {
  BudgetRangePreference.oneToThree => price >= 1000000 && price <= 3000000,
  BudgetRangePreference.threeToSix => price > 3000000 && price <= 6000000,
  BudgetRangePreference.sixPlus => price > 6000000,
};

bool _terrainMatches(TerrainPreference preference, String terrain) {
  final value = terrain.toLowerCase();
  return switch (preference) {
    TerrainPreference.flat => value.contains('flat'),
    TerrainPreference.gentlySloping =>
      value.contains('slop') || value.contains('gently'),
    TerrainPreference.any => true,
  };
}

bool _utilitiesMatch(UtilityRequirement requirement, String utilities) {
  final value = utilities.toLowerCase();
  final hasPower =
      value.contains('power') ||
      value.contains('electric') ||
      value.contains('ceneco') ||
      value.contains('noreco');
  final hasWater = value.contains('water') || value.contains('municipal');
  return switch (requirement) {
    UtilityRequirement.powerWater => hasPower && hasWater,
    UtilityRequirement.powerOnly => hasPower,
    UtilityRequirement.offgridReady =>
      value.contains('off-grid') ||
          value.contains('offgrid') ||
          value.contains('off grid') ||
          value.contains('solar'),
  };
}

bool _roadUnavailable(String roadAccess) {
  final value = roadAccess.toLowerCase();
  return value.contains('none') ||
      value.contains('no road') ||
      value.contains('unavailable') ||
      value.contains('landlocked');
}

WorkspaceSuitabilityResult evaluateWorkspaceSuitability({
  required WorkspacePreferences preferences,
  required Listing listing,
}) {
  final matched = <WorkspaceSuitabilityItem>[];
  final unmatched = <WorkspaceSuitabilityItem>[];
  final unknown = <WorkspaceSuitabilityItem>[];

  void add(
    bool isMatched,
    String id,
    String label,
    String detail, {
    bool informational = false,
  }) {
    final item = WorkspaceSuitabilityItem(id: id, label: label, detail: detail);
    if (informational) {
      matched.add(item);
    } else if (isMatched) {
      matched.add(item);
    } else {
      unmatched.add(item);
    }
  }

  final propertyType = _text(listing.propertyType);
  if (propertyType.isEmpty) {
    unknown.add(
      WorkspaceSuitabilityItem(
        id: 'purpose',
        label: 'Property Purpose',
        detail:
            'Preferred ${preferences.purpose.label} · listing purpose not recorded',
      ),
    );
  } else {
    final detected = _purposeForType(propertyType);
    if (detected == null) {
      unknown.add(
        WorkspaceSuitabilityItem(
          id: 'purpose',
          label: 'Property Purpose',
          detail:
              'Preferred ${preferences.purpose.label} · listing type "$propertyType" is unclear',
        ),
      );
    } else {
      add(
        detected == preferences.purpose,
        'purpose',
        'Property Purpose',
        'Preferred ${preferences.purpose.label} · listing is $propertyType',
      );
    }
  }

  final wantedLocation = _text(preferences.location);
  final listingLocation = _locationLabel(listing);
  if (wantedLocation.isEmpty) {
    unknown.add(
      const WorkspaceSuitabilityItem(
        id: 'location',
        label: 'Preferred Location',
        detail: 'Preferred location not set',
      ),
    );
  } else if (listingLocation.isEmpty) {
    unknown.add(
      WorkspaceSuitabilityItem(
        id: 'location',
        label: 'Preferred Location',
        detail: 'Preferred $wantedLocation · listing location not recorded',
      ),
    );
  } else {
    add(
      listingLocation.toLowerCase().contains(wantedLocation.toLowerCase()),
      'location',
      'Preferred Location',
      'Preferred $wantedLocation · listing in $listingLocation',
    );
  }

  final price = listing.price ?? 0;
  if (price <= 0) {
    unknown.add(
      WorkspaceSuitabilityItem(
        id: 'budget',
        label: 'Budget Range',
        detail: '${preferences.budgetRange.label} · asking price not available',
      ),
    );
  } else {
    add(
      _budgetMatches(preferences.budgetRange, price),
      'budget',
      'Budget Range',
      '${preferences.budgetRange.label} · asking ${php(price)}',
    );
  }

  final area = listing.areaSqm;
  if (area <= 0) {
    unknown.add(
      WorkspaceSuitabilityItem(
        id: 'area',
        label: 'Minimum Lot Area',
        detail:
            'Minimum ${sqm(preferences.minAreaSqm)} · lot area not recorded',
      ),
    );
  } else {
    add(
      area >= preferences.minAreaSqm,
      'area',
      'Minimum Lot Area',
      'Minimum ${sqm(preferences.minAreaSqm)} · listing ${sqm(area.round())}',
    );
  }

  final road = _text(listing.roadAccess);
  if (preferences.roadAccess == RoadAccessPreference.any) {
    add(
      true,
      'road',
      'Road Access',
      road.isEmpty
          ? 'Any road access accepted'
          : 'Any road access accepted · $road',
      informational: true,
    );
  } else if (road.isEmpty) {
    unknown.add(
      WorkspaceSuitabilityItem(
        id: 'road',
        label: 'Road Access',
        detail:
            'Preferred ${preferences.roadAccess.label.toLowerCase()} access · road access not recorded',
      ),
    );
  } else {
    add(
      !_roadUnavailable(road),
      'road',
      'Road Access',
      '${preferences.roadAccess.label} · $road',
    );
  }

  final terrain = _text(listing.terrain);
  if (preferences.terrain == TerrainPreference.any) {
    add(
      true,
      'terrain',
      'Terrain',
      terrain.isEmpty
          ? 'Any terrain accepted'
          : 'Any terrain accepted · $terrain',
      informational: true,
    );
  } else if (terrain.isEmpty) {
    unknown.add(
      WorkspaceSuitabilityItem(
        id: 'terrain',
        label: 'Terrain',
        detail: 'Preferred ${preferences.terrain.label} · terrain not recorded',
      ),
    );
  } else {
    add(
      _terrainMatches(preferences.terrain, terrain),
      'terrain',
      'Terrain',
      'Preferred ${preferences.terrain.label} · listing is $terrain',
    );
  }

  final utilities = _text(listing.utilities);
  if (utilities.isEmpty) {
    unknown.add(
      WorkspaceSuitabilityItem(
        id: 'utilities',
        label: 'Utility Requirements',
        detail: '${preferences.utilities.label} · utilities not recorded',
      ),
    );
  } else {
    add(
      _utilitiesMatch(preferences.utilities, utilities),
      'utilities',
      'Utility Requirements',
      '${preferences.utilities.label} · listing has $utilities',
    );
  }

  return WorkspaceSuitabilityResult(
    matched: matched,
    unmatched: unmatched,
    unknown: unknown,
  );
}
