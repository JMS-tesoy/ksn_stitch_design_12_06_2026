import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ksn_stitch_design_12_06_2026/state/compare_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/listings_providers.dart';
import 'package:ksn_stitch_design_12_06_2026/state/providers.dart';

import 'support/fake_repositories.dart';

void main() {
  group('compare notifier', () {
    test('adds, removes and clears ids in selection order', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(compareIdsProvider.notifier);

      expect(notifier.toggle('a'), CompareToggleResult.added);
      expect(notifier.toggle('b'), CompareToggleResult.added);
      expect(container.read(compareIdsProvider), ['a', 'b']);
      expect(container.read(compareCountProvider), 2);

      expect(notifier.toggle('a'), CompareToggleResult.removed);
      expect(container.read(compareIdsProvider), ['b']);

      notifier.remove('b');
      expect(container.read(compareIdsProvider), isEmpty);

      notifier.toggle('a');
      notifier.toggle('b');
      notifier.clear();
      expect(container.read(compareIdsProvider), isEmpty);
    });

    test('caps the selection at four', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(compareIdsProvider.notifier);
      for (final id in ['a', 'b', 'c', 'd']) {
        expect(notifier.toggle(id), CompareToggleResult.added);
      }
      expect(notifier.toggle('e'), CompareToggleResult.full);
      expect(container.read(compareIdsProvider), ['a', 'b', 'c', 'd']);
    });
  });

  test('resolves selected ids against the catalog in order', () async {
    final container = ProviderContainer(
      overrides: [
        listingsRepositoryProvider.overrideWithValue(
          FakeListingsRepository([
            testListing(id: 'KSN01'),
            testListing(id: 'KSN02', slug: 'ksn02'),
            testListing(id: 'KSN03', slug: 'ksn03'),
          ]),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(listingsProvider.future);
    final notifier = container.read(compareIdsProvider.notifier);
    notifier.toggle('KSN03');
    notifier.toggle('missing');
    notifier.toggle('KSN01');

    expect(
      container.read(compareListingsProvider).map((l) => l.id).toList(),
      ['KSN03', 'KSN01'],
    );
  });
}
