import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/auth_models.dart';
import '../../config/supabase_config.dart';
import '../../data/listing_filters.dart';
import '../../data/repositories/agent_listings_repository.dart';
import '../../data/repositories/repo_errors.dart';
import '../../models/listing.dart';
import '../../router/navigation.dart';
import '../../state/agent_listings_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_widgets.dart';
import 'agent_common.dart';

const List<String> kTitleStatusOptions = [
  'Clean title · TCT',
  'Tax Declaration',
  'Transfer in progress',
  'Mother title · for segregation',
];

const List<String> _coverFiles = [
  'ksn01-1.jpg',
  'ksn02-1.jpg',
  'ksna-1.jpg',
  'ksnbl-1.jpg',
  'ksnbsl-1.jpg',
  'ksnc1-1.jpg',
];

List<String> _coverChoices() => [
  for (final file in _coverFiles)
    SupabaseConfig.listingPhotoUrl('/images/listings/$file'),
];

String _numberText(double? value) {
  if (value == null || value <= 0) return '';
  if (value == value.roundToDouble()) return value.round().toString();
  return value.toString();
}

class ListingEditorScreen extends ConsumerWidget {
  const ListingEditorScreen({super.key, this.listingId});
  final String? listingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = listingId?.trim() ?? '';
    if (id.isEmpty) return const _ListingEditorForm();
    final async = ref.watch(agentListingsProvider);
    final listings = async.valueOrNull;
    if (listings == null) {
      return Scaffold(
        backgroundColor: KsnColors.surface,
        body: SafeArea(
          child: Column(
            children: [
              KsnHeader(
                title: 'Edit listing',
                onBack: () => ksnPop(context, fallback: '/agent/listings'),
              ),
              Expanded(
                child: switch (async) {
                  AsyncError(:final error) => KsnErrorView(
                    message: repositoryErrorMessage(
                      error,
                      'Unable to load this listing. Please try again.',
                    ),
                    onRetry: () =>
                        ref.read(agentListingsProvider.notifier).refresh(),
                  ),
                  _ => const KsnLoading(label: 'Loading listing…'),
                },
              ),
            ],
          ),
        ),
      );
    }
    Listing? listing;
    for (final item in listings) {
      if (item.id == id) {
        listing = item;
        break;
      }
    }
    if (listing == null) {
      return KsnPage(
        title: 'Edit listing',
        onBack: () => ksnPop(context, fallback: '/agent/listings'),
        child: Column(
          children: [
            const KsnNotice(
              message: 'We could not find that listing.',
              tone: KsnNoticeTone.error,
            ),
            const SizedBox(height: 12),
            KsnButton(
              label: 'Back to listings',
              style: KsnButtonStyle.outlined,
              onPressed: () => context.go('/agent/listings'),
            ),
          ],
        ),
      );
    }
    return _ListingEditorForm(key: ValueKey(listing.id), listing: listing);
  }
}

class _ListingEditorForm extends ConsumerStatefulWidget {
  const _ListingEditorForm({super.key, this.listing});
  final Listing? listing;

  @override
  ConsumerState<_ListingEditorForm> createState() => _ListingEditorFormState();
}

class _ListingEditorFormState extends ConsumerState<_ListingEditorForm> {
  final _title = TextEditingController();
  final _barangay = TextEditingController();
  final _price = TextEditingController();
  final _area = TextEditingController();
  final _description = TextEditingController();
  String _city = '';
  String _propertyType = kPropertyTypeOptions.first;
  String _titleStatus = kTitleStatusOptions.first;
  String _image = '';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final listing = widget.listing;
    final covers = _coverChoices();
    if (listing == null) {
      _image = covers.first;
      return;
    }
    _title.text = listing.title;
    _city = listing.city;
    _barangay.text = listing.barangay ?? '';
    _propertyType = listing.propertyType.isEmpty
        ? kPropertyTypeOptions.first
        : listing.propertyType;
    _titleStatus =
        kTitleStatusOptions.contains(listing.titleStatus)
        ? listing.titleStatus!
        : kTitleStatusOptions.first;
    _price.text = listing.price?.toString() ?? '';
    _area.text = _numberText(listing.areaSqm);
    _description.text = listing.description;
    final cover = listing.coverPath.isEmpty
        ? ''
        : SupabaseConfig.listingPhotoUrl(listing.coverPath);
    _image = cover.isEmpty ? covers.first : cover;
  }

  @override
  void dispose() {
    _title.dispose();
    _barangay.dispose();
    _price.dispose();
    _area.dispose();
    _description.dispose();
    super.dispose();
  }

  List<String> get _cityOptions => [
    ...kCityList,
    if (_city.isNotEmpty && !kCityList.contains(_city)) _city,
  ];

  List<String> get _propertyTypeOptions => [
    ...kPropertyTypeOptions,
    if (_propertyType.isNotEmpty &&
        !kPropertyTypeOptions.contains(_propertyType))
      _propertyType,
  ];

  List<String> get _imageChoices {
    final covers = _coverChoices();
    if (_image.isNotEmpty && !covers.contains(_image)) {
      return [_image, ...covers];
    }
    return covers;
  }

  bool get _valid {
    final title = _title.text.trim();
    final barangay = _barangay.text.trim();
    final price = int.tryParse(_price.text.trim());
    final area = double.tryParse(_area.text.trim());
    return title.length >= 8 &&
        title.length <= 90 &&
        _city.isNotEmpty &&
        barangay.length >= 2 &&
        barangay.length <= 40 &&
        price != null &&
        price >= 500000 &&
        area != null &&
        area >= 100 &&
        _description.text.length <= 500;
  }

  Future<void> _save({required String mode}) async {
    if (_saving || !_valid) return;
    final price = int.tryParse(_price.text.trim());
    final area = double.tryParse(_area.text.trim());
    if (price == null || area == null) return;
    final barangay = _barangay.text.trim();
    final description = _description.text.trim();
    final input = AgentListingInput(
      title: _title.text.trim(),
      city: _city,
      barangay: barangay,
      propertyType: _propertyType,
      price: price,
      areaSqm: area,
      description: description.isEmpty
          ? 'A newly listed ${_propertyType.toLowerCase()} in $barangay, $_city.'
          : description,
      titleStatus: _titleStatus,
      image: _image,
    );
    setState(() => _saving = true);
    try {
      final notifier = ref.read(agentListingsProvider.notifier);
      final listing = widget.listing;
      if (listing != null) {
        await notifier.updateListing(listing.id, input);
        if (!mounted) return;
        showKsnToast(context, '${input.title} updated.');
        ksnPop(context, fallback: '/agent/listings');
      } else {
        final created = await notifier.create(
          input,
          status: mode == 'draft' ? 'draft' : 'active',
        );
        if (!mounted) return;
        if (mode == 'draft') {
          showKsnToast(context, 'Draft saved as ${created.id}.');
          ksnPop(context, fallback: '/agent/listings');
        } else {
          showKsnToast(
            context,
            '${created.title} is now live in your workspace.',
          );
          context.pushReplacement(
            '/agent/listing-published?lot=${Uri.encodeQueryComponent(created.id)}',
          );
        }
      }
    } on KsnActionException catch (error) {
      if (mounted) showKsnToast(context, error.message);
    } catch (error) {
      if (mounted) showKsnToast(context, agentActionError(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.listing != null;
    final valid = _valid;
    return KsnPage(
      title: editing ? 'Edit listing' : 'New listing',
      subtitle: 'Agent workspace',
      onBack: () => ksnPop(context, fallback: '/agent/listings'),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (editing)
            KsnButton(
              label: _saving ? 'Saving...' : 'Save changes',
              height: 48,
              onPressed: valid && !_saving
                  ? () => _save(mode: 'edit')
                  : null,
            )
          else
            Row(
              children: [
                Expanded(
                  child: KsnButton(
                    label: _saving ? 'Saving...' : 'Save as draft',
                    style: KsnButtonStyle.outlined,
                    height: 44,
                    onPressed: valid && !_saving
                        ? () => _save(mode: 'draft')
                        : null,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: KsnButton(
                    label: _saving ? 'Publishing...' : 'Publish listing',
                    height: 44,
                    onPressed: valid && !_saving
                        ? () => _save(mode: 'publish')
                        : null,
                  ),
                ),
              ],
            ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: _saving
                ? null
                : () => ksnPop(context, fallback: '/agent/listings'),
            child: Text('Cancel', style: KsnText.labelMd.variant),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            editing ? 'EDIT PARCEL' : 'NEW PARCEL',
            style: KsnText.labelSm.variant.weight(FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: editing ? 'Refine this ' : 'Add land to your '),
                TextSpan(
                  text: editing ? 'listing.' : 'workspace.',
                  style: KsnText.headlineMd
                      .colored(KsnColors.primary)
                      .copyWith(fontStyle: FontStyle.italic),
                ),
              ],
            ),
            style: KsnText.headlineMd,
          ),
          const SizedBox(height: 18),
          KsnTextField(
            label: 'Listing title',
            hint: 'e.g. Sunrise Ridge Estate Lot',
            controller: _title,
            onChanged: (_) => setState(() {}),
            inputFormatters: [LengthLimitingTextInputFormatter(90)],
          ),
          const SizedBox(height: 14),
          _SelectField(
            label: 'City',
            value: _city,
            hint: 'Select a city',
            options: _cityOptions,
            onChanged: (value) => setState(() => _city = value),
          ),
          const SizedBox(height: 14),
          KsnTextField(
            label: 'Barangay',
            hint: 'e.g. Alangilan',
            controller: _barangay,
            onChanged: (_) => setState(() {}),
            inputFormatters: [LengthLimitingTextInputFormatter(40)],
          ),
          const SizedBox(height: 14),
          _SelectField(
            label: 'Land type',
            value: _propertyType,
            hint: 'Select a land type',
            options: _propertyTypeOptions,
            onChanged: (value) => setState(() => _propertyType = value),
          ),
          const SizedBox(height: 14),
          _SelectField(
            label: 'Title status',
            value: _titleStatus,
            hint: 'Select a title status',
            options: kTitleStatusOptions,
            onChanged: (value) => setState(() => _titleStatus = value),
          ),
          const SizedBox(height: 14),
          KsnTextField(
            label: 'Asking price (₱)',
            hint: '4,200,000',
            controller: _price,
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(12),
            ],
          ),
          const SizedBox(height: 14),
          KsnTextField(
            label: 'Lot area (m²)',
            hint: '1,050',
            controller: _area,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              LengthLimitingTextInputFormatter(12),
            ],
          ),
          const SizedBox(height: 14),
          KsnTextField(
            label: 'Description',
            hint: 'What makes this parcel worth walking?',
            controller: _description,
            maxLines: 5,
            onChanged: (_) => setState(() {}),
            inputFormatters: [LengthLimitingTextInputFormatter(500)],
          ),
          const SizedBox(height: 16),
          Text('Cover photo', style: KsnText.labelMd.variant),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 4 / 3,
            children: [
              for (final url in _imageChoices)
                _CoverTile(
                  url: url,
                  selected: _image == url,
                  onTap: () => setState(() => _image = url),
                ),
            ],
          ),
          if (!valid) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                const Icon(
                  Icons.image_outlined,
                  size: 14,
                  color: KsnColors.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Add a title, city, barangay, price, and area to continue.',
                    style: KsnText.labelSm.variant,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Text(
            'Listings are saved to your account — published parcels appear in the public catalog.',
            textAlign: TextAlign.center,
            style: KsnText.labelSm.variant,
          ),
        ],
      ),
    );
  }
}

class _SelectField extends StatelessWidget {
  const _SelectField({
    required this.label,
    required this.value,
    required this.hint,
    required this.options,
    required this.onChanged,
  });

  final String label, value, hint;
  final List<String> options;
  final ValueChanged<String> onChanged;

  Future<void> _open(BuildContext context) async {
    final picked = await showKsnSheet<String>(
      context,
      (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const KsnSheetHandle(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(label, style: KsnText.headlineSm),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
                children: [
                  for (final option in options)
                    ListTile(
                      title: Text(
                        option,
                        style: KsnText.bodyLg.weight(
                          option == value ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                      trailing: option == value
                          ? const Icon(Icons.check, color: KsnColors.primary)
                          : null,
                      onTap: () => Navigator.of(sheetContext).pop(option),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: KsnText.labelMd.variant),
      const SizedBox(height: 6),
      InkWell(
        borderRadius: BorderRadius.circular(KsnRadius.md),
        onTap: () => _open(context),
        child: InputDecorator(
          decoration: const InputDecoration(
            suffixIcon: Icon(
              Icons.expand_more,
              color: KsnColors.onSurfaceVariant,
            ),
            constraints: BoxConstraints(minHeight: 48),
          ),
          child: Text(
            value.isEmpty ? hint : value,
            style: value.isEmpty ? KsnText.bodyLg.variant : KsnText.bodyLg,
          ),
        ),
      ),
    ],
  );
}

class _CoverTile extends StatelessWidget {
  const _CoverTile({
    required this.url,
    required this.selected,
    required this.onTap,
  });

  final String url;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(KsnRadius.sm),
        border: Border.all(
          color: selected ? KsnColors.primary : Colors.transparent,
          width: 2,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          KsnImage(url, radius: KsnRadius.sm),
          if (selected)
            Positioned(
              right: 4,
              top: 4,
              child: Container(
                width: 20,
                height: 20,
                decoration: const BoxDecoration(
                  color: KsnColors.primary,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check,
                  size: 14,
                  color: KsnColors.onPrimary,
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

// ───────────────────────── Listing published ─────────────────────────

class ListingPublishedScreen extends ConsumerWidget {
  const ListingPublishedScreen({super.key, this.lotId});
  final String? lotId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = lotId?.trim() ?? '';
    final listing = id.isEmpty
        ? null
        : ref.watch(agentListingByIdProvider(id));
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: KsnColors.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_circle,
              size: 36,
              color: KsnColors.primary,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            listing == null
                ? 'Listing published'
                : '${listing.title} is now live',
            textAlign: TextAlign.center,
            style: KsnText.headlineSm,
          ),
          const SizedBox(height: 8),
          Text(
            'Your parcel appears in the public catalog right away. Boost it or manage its status any time from your workspace.',
            textAlign: TextAlign.center,
            style: KsnText.bodyMd.variant,
          ),
          if (listing != null) ...[
            const SizedBox(height: 16),
            KsnCard(
              color: KsnColors.surfaceLow,
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  KsnImage(
                    listing.cover,
                    radius: KsnRadius.md,
                    width: 56,
                    height: 56,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${listingPrice(listing)} · ${sqm(listing.areaSqm)}',
                          style: KsnText.titleMd.tabular,
                        ),
                        Text(
                          listing.locationLine,
                          style: KsnText.labelMd.variant,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (listing != null && listing.status == 'active') ...[
            KsnButton(
              label: 'Boost listing',
              icon: Icons.rocket_launch_outlined,
              onPressed: () => context.pushReplacement(
                '/agent/boost-listing?lot=${Uri.encodeQueryComponent(listing.id)}',
              ),
            ),
            const SizedBox(height: 8),
            KsnButton(
              label: 'Preview lot',
              style: KsnButtonStyle.outlined,
              onPressed: () =>
                  context.pushReplacement('/property/${listing.id}'),
            ),
            const SizedBox(height: 8),
          ],
          TextButton(
            onPressed: () => context.go('/agent/dashboard'),
            child: Text('Back to Agent Dashboard', style: KsnText.labelLg.variant),
          ),
        ],
      ),
    );
  }
}
