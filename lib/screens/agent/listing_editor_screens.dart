import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../config/supabase_config.dart';
import '../../data/geo.dart';
import '../../data/listing_filters.dart';
import '../../data/listing_uploads.dart';
import '../../data/mock_data.dart' show Assets;
import '../../data/repositories/agent_listings_repository.dart';
import '../../data/repositories/repo_errors.dart';
import '../../data/verification_docs.dart';
import '../../models/listing.dart';
import '../../router/navigation.dart';
import '../../state/agent_listings_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_widgets.dart';
import 'agent_common.dart';

const List<String> kListingPropertyTypes = [
  'Residential Lot',
  'Farm Lot',
  'Beachfront',
  'Commercial Lot',
  'Hillside Lot',
  'Agricultural Land',
  'Vacant Land',
  'Coastal Land',
];

const List<String> kTitleStatusOptions = [
  'Clean title · TCT',
  'Tax Declaration',
  'Transfer in progress',
  'Mother title · for segregation',
];

const List<({String id, String title, String detail})> kListingDocDefs = [
  (
    id: 'tct',
    title: 'Clean Title (TCT / OCT)',
    detail: 'Required for Verified badge',
  ),
  (
    id: 'rpt',
    title: 'Latest Tax Dec / RPT',
    detail: 'Real property tax receipt',
  ),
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
  String _province = 'Negros Oriental';
  String _propertyType = kListingPropertyTypes.first;
  String _titleStatus = kTitleStatusOptions.first;
  final Set<String> _paymentTerms = {};
  final List<String> _images = [];
  final Set<String> _utilityAccess = {};
  final Map<String, ListingDocumentRef> _documents = {};
  bool _roadRightOfWay = false;
  bool _floodFree = false;
  double? _latitude;
  double? _longitude;
  bool _pinTouched = false;
  int _step = 0;
  bool _saving = false;
  bool _uploadingPhoto = false;
  String? _uploadingDoc;

  @override
  void initState() {
    super.initState();
    final listing = widget.listing;
    final covers = _coverChoices();
    if (listing == null) {
      _images.add(covers.first);
      _paymentTerms.add(kListingPaymentTerms.first);
      return;
    }
    _title.text = listing.title;
    _city = listing.city;
    if (listing.province.isNotEmpty) _province = listing.province;
    _barangay.text = listing.barangay ?? '';
    _propertyType = listing.propertyType.isEmpty
        ? kListingPropertyTypes.first
        : listing.propertyType;
    _titleStatus = kTitleStatusOptions.contains(listing.titleStatus)
        ? listing.titleStatus!
        : kTitleStatusOptions.first;
    _price.text = listing.price?.toString() ?? '';
    _area.text = _numberText(listing.areaSqm);
    _description.text = listing.description;
    for (final path in listing.images) {
      final url = SupabaseConfig.listingPhotoUrl(path);
      if (url.isNotEmpty && !_images.contains(url)) _images.add(url);
    }
    if (_images.isEmpty) _images.add(covers.first);
    _paymentTerms.addAll(listing.paymentTerms);
    if (_paymentTerms.isEmpty) _paymentTerms.add(kListingPaymentTerms.first);
    _utilityAccess.addAll(
      utilityTokensFromListing(listing.roadAccess, listing.utilities),
    );
    _documents.addAll(listing.documents);
    _roadRightOfWay = listing.roadRightOfWayVerified;
    _floodFree = listing.floodFreeElevated;
    _latitude = listing.latitude;
    _longitude = listing.longitude;
    _pinTouched = listing.latitude != null && listing.longitude != null;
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

  List<String> get _provinceOptions => [
    ...kProvinceList,
    if (_province.isNotEmpty && !kProvinceList.contains(_province)) _province,
  ];

  List<String> get _propertyTypeOptions => [
    ...kListingPropertyTypes,
    if (_propertyType.isNotEmpty &&
        !kListingPropertyTypes.contains(_propertyType))
      _propertyType,
  ];

  List<String> get _utilityOptions => [
    ...kListingUtilityOptions,
    for (final token in _utilityAccess)
      if (!kListingUtilityOptions.contains(token)) token,
  ];

  int? get _parsedPrice => int.tryParse(_price.text.trim());

  double? get _parsedArea => double.tryParse(_area.text.trim());

  double? get _pricePerSqm {
    final price = _parsedPrice;
    final area = _parsedArea;
    if (price == null || area == null || price <= 0 || area <= 0) return null;
    return price / area;
  }

  bool get _detailsValid {
    final title = _title.text.trim();
    final barangay = _barangay.text.trim();
    final price = _parsedPrice;
    final area = _parsedArea;
    return title.length >= 8 &&
        title.length <= 90 &&
        _city.isNotEmpty &&
        _provinceOptions.contains(_province) &&
        barangay.length >= 2 &&
        barangay.length <= 40 &&
        price != null &&
        price >= 500000 &&
        price <= 1000000000000 &&
        area != null &&
        area >= 100 &&
        area <= 10000000 &&
        _description.text.length <= 500 &&
        _paymentTerms.isNotEmpty;
  }

  bool get _photosValid =>
      _images.isNotEmpty && _images.length <= kListingMaxPhotos;

  bool get _canSave => _detailsValid && _photosValid;

  ({double lat, double lng}) get _pinPoint {
    if (_pinTouched && _latitude != null && _longitude != null) {
      return (lat: _latitude!, lng: _longitude!);
    }
    final center = kBarangayCenters[_city]?[_barangay.text.trim()];
    if (center != null) return (lat: center.lat, lng: center.lng);
    final town = kTownCenters[_city];
    if (town != null) return (lat: town.lat, lng: town.lng);
    return (lat: 9.1890, lng: 123.2680);
  }

  int get _readinessReady {
    var ready = 0;
    for (final def in kListingDocDefs) {
      if (_documents[def.id] != null) ready += 1;
    }
    if (_roadRightOfWay) ready += 1;
    if (_floodFree) ready += 1;
    return ready;
  }

  int get _readinessPercent {
    final total = kListingDocDefs.length + 2;
    return ((_readinessReady * 100) / total).round();
  }

  String _docDetail(String base) {
    if (base == 'Real property tax receipt') {
      return '${DateTime.now().year} real property tax receipt';
    }
    return base;
  }

  Future<void> _addPhotos() async {
    if (_uploadingPhoto) return;
    final remaining = kListingMaxPhotos - _images.length;
    if (remaining <= 0) {
      showKsnToast(
        context,
        'You can add up to $kListingMaxPhotos photos per listing.',
      );
      return;
    }
    final picker = ref.read(listingPhotoPickerProvider);
    final List<ListingPhotoPick> picks;
    try {
      picks = await picker(remaining);
    } catch (_) {
      if (mounted) {
        showKsnToast(
          context,
          'We could not open your photo library. Please try again.',
        );
      }
      return;
    }
    if (picks.isEmpty || !mounted) return;
    if (picks.length > remaining) {
      showKsnToast(
        context,
        'You can add up to $kListingMaxPhotos photos per listing.',
      );
      return;
    }
    for (final pick in picks) {
      final problem = listingPhotoPickError(pick);
      if (problem != null) {
        showKsnToast(context, problem);
        return;
      }
    }
    setState(() => _uploadingPhoto = true);
    var added = 0;
    try {
      final notifier = ref.read(agentListingsProvider.notifier);
      for (final pick in picks) {
        final detected = detectListingPhotoMime(pick.bytes)!;
        final url = await notifier.uploadPhoto(
          bytes: pick.bytes,
          fileName: pick.name,
          mime: detected.mime,
          extension: detected.extension,
        );
        if (!mounted) return;
        setState(() {
          if (_images.length < kListingMaxPhotos) _images.add(url);
        });
        added += 1;
      }
      if (mounted) {
        showKsnToast(
          context,
          '$added ${added == 1 ? 'photo' : 'photos'} added.',
        );
      }
    } on KsnActionException catch (error) {
      if (mounted) showKsnToast(context, error.message);
    } catch (error) {
      if (mounted) showKsnToast(context, agentActionError(error));
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  Future<void> _uploadDoc(String docId) async {
    if (_uploadingDoc != null) return;
    final picker = ref.read(listingDocumentPickerProvider);
    final VerificationDocPick? pick;
    try {
      pick = await picker();
    } catch (_) {
      if (mounted) {
        showKsnToast(
          context,
          'We could not open your files. Please try again.',
        );
      }
      return;
    }
    if (pick == null || !mounted || _uploadingDoc != null) return;
    final problem = listingDocPickError(pick);
    if (problem != null) {
      showKsnToast(context, problem);
      return;
    }
    final detected = detectVerificationDocMime(pick.bytes)!;
    setState(() => _uploadingDoc = docId);
    try {
      final refDoc = await ref
          .read(agentListingsProvider.notifier)
          .uploadDocument(
            bytes: pick.bytes,
            fileName: pick.name,
            mime: detected.mime,
            extension: detected.extension,
          );
      if (!mounted) return;
      setState(() => _documents[docId] = refDoc);
      final def = kListingDocDefs.firstWhere((item) => item.id == docId);
      showKsnToast(context, '${def.title} attached.');
    } on KsnActionException catch (error) {
      if (mounted) showKsnToast(context, error.message);
    } catch (error) {
      if (mounted) showKsnToast(context, agentActionError(error));
    } finally {
      if (mounted) setState(() => _uploadingDoc = null);
    }
  }

  Future<void> _save({required String mode}) async {
    if (_saving || !_canSave) return;
    final price = _parsedPrice;
    final area = _parsedArea;
    if (price == null || area == null) return;
    final barangay = _barangay.text.trim();
    final description = _description.text.trim();
    final pin = _pinPoint;
    final orderedTerms = [
      for (final term in kListingPaymentTerms)
        if (_paymentTerms.contains(term)) term,
      for (final term in _paymentTerms)
        if (!kListingPaymentTerms.contains(term)) term,
    ];
    final orderedAccess = [
      for (final token in _utilityOptions)
        if (_utilityAccess.contains(token)) token,
    ];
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
      image: _images.first,
      images: List.of(_images),
      province: _province,
      paymentTerms: orderedTerms,
      utilityAccess: orderedAccess,
      latitude: pin.lat,
      longitude: pin.lng,
      documents: Map.of(_documents),
      roadRightOfWayVerified: _roadRightOfWay,
      floodFreeElevated: _floodFree,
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
          status: mode == 'draft' ? 'draft' : 'pending_review',
        );
        if (!mounted) return;
        if (mode == 'draft') {
          showKsnToast(context, 'Draft saved as ${created.id}.');
          ksnPop(context, fallback: '/agent/listings');
        } else {
          showKsnToast(context, '${created.title} submitted for review.');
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

  void _back() {
    if (_step == 1) {
      setState(() => _step = 0);
      return;
    }
    ksnPop(context, fallback: '/agent/listings');
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.listing != null;
    return KsnPage(
      title: _step == 0
          ? (editing ? 'Edit listing' : 'Post a lot')
          : 'Photos & pin',
      subtitle: 'Agent workspace',
      onBack: _back,
      trailing: KsnPill(
        _step == 0 ? 'Step 1 of 2' : 'Step 2 of 2',
        bg: _step == 0
            ? KsnColors.surfaceContainer
            : KsnColors.primaryContainer,
        fg: _step == 0
            ? KsnColors.onSurfaceVariant
            : KsnColors.onPrimaryContainer,
      ),
      bottom: _bottomBar(editing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _StepProgress(step: _step),
          const SizedBox(height: 16),
          if (_step == 0) ..._detailsStep(editing) else ..._photosStep(editing),
        ],
      ),
    );
  }

  Widget _bottomBar(bool editing) {
    final busy = _saving;
    if (_step == 0) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          KsnButton(
            label: 'Continue to photos & pin',
            height: 48,
            onPressed: _detailsValid ? () => setState(() => _step = 1) : null,
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: busy
                ? null
                : () => ksnPop(context, fallback: '/agent/listings'),
            child: Text('Cancel', style: KsnText.labelMd.variant),
          ),
        ],
      );
    }
    if (editing) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          KsnButton(
            label: busy ? 'Saving...' : 'Save changes',
            height: 48,
            onPressed: _canSave && !busy ? () => _save(mode: 'edit') : null,
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: busy
                ? null
                : () => ksnPop(context, fallback: '/agent/listings'),
            child: Text('Cancel', style: KsnText.labelMd.variant),
          ),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: KsnButton(
                label: busy ? 'Saving...' : 'Save as draft',
                style: KsnButtonStyle.outlined,
                height: 44,
                onPressed: _canSave && !busy
                    ? () => _save(mode: 'draft')
                    : null,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: KsnButton(
                label: busy ? 'Submitting...' : 'Publish lot listing',
                height: 44,
                onPressed: _canSave && !busy
                    ? () => _save(mode: 'publish')
                    : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        TextButton(
          onPressed: busy
              ? null
              : () => ksnPop(context, fallback: '/agent/listings'),
          child: Text('Cancel', style: KsnText.labelMd.variant),
        ),
      ],
    );
  }

  List<Widget> _detailsStep(bool editing) {
    final pps = _pricePerSqm;
    return [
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
      Text('Land classification', style: KsnText.labelMd.variant),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final type in _propertyTypeOptions)
            KsnChip(
              type,
              key: ValueKey('listing-type-$type'),
              compact: true,
              wrapLabel: true,
              selected: _propertyType == type,
              onTap: () => setState(() => _propertyType = type),
            ),
        ],
      ),
      const SizedBox(height: 16),
      Text('Province', style: KsnText.labelMd.variant),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final province in _provinceOptions)
            KsnChip(
              province,
              key: ValueKey('listing-province-$province'),
              compact: true,
              wrapLabel: true,
              selected: _province == province,
              onTap: () => setState(() => _province = province),
            ),
        ],
      ),
      const SizedBox(height: 16),
      _SelectField(
        label: 'City / Town',
        value: _city,
        hint: 'Select a city',
        options: _cityOptions,
        onChanged: (value) => setState(() => _city = value),
      ),
      const SizedBox(height: 14),
      KsnTextField(
        label: 'Barangay',
        hint: 'e.g. Poblacion II',
        controller: _barangay,
        onChanged: (_) => setState(() {}),
        inputFormatters: [LengthLimitingTextInputFormatter(40)],
      ),
      const SizedBox(height: 14),
      KsnTextField(
        label: 'Listing headline',
        hint: 'e.g. 1,014 sqm Mountain and Ocean View Lot in Dauin',
        controller: _title,
        onChanged: (_) => setState(() {}),
        inputFormatters: [LengthLimitingTextInputFormatter(90)],
      ),
      const SizedBox(height: 14),
      KsnTextField(
        label: 'Total price (₱)',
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
        label: 'Lot area (sqm)',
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
      _PricePerSqmCard(pricePerSqm: pps),
      const SizedBox(height: 14),
      KsnTextField(
        label: 'Description',
        hint: 'What makes this parcel worth walking?',
        controller: _description,
        maxLines: 4,
        onChanged: (_) => setState(() {}),
        inputFormatters: [LengthLimitingTextInputFormatter(500)],
      ),
      const SizedBox(height: 16),
      Text('Title & legal status', style: KsnText.labelMd.variant),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final status in kTitleStatusOptions)
            KsnChip(
              status,
              key: ValueKey('listing-title-status-$status'),
              compact: true,
              wrapLabel: true,
              selected: _titleStatus == status,
              onTap: () => setState(() => _titleStatus = status),
            ),
        ],
      ),
      const SizedBox(height: 16),
      Text('Accepted payment terms', style: KsnText.labelMd.variant),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final term in kListingPaymentTerms)
            KsnChip(
              term,
              key: ValueKey('listing-payment-$term'),
              compact: true,
              wrapLabel: true,
              selected: _paymentTerms.contains(term),
              onTap: () => setState(() {
                if (_paymentTerms.contains(term)) {
                  if (_paymentTerms.length > 1) _paymentTerms.remove(term);
                } else {
                  _paymentTerms.add(term);
                }
              }),
            ),
        ],
      ),
      if (!_detailsValid) ...[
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
        'Listings are saved to your account — submitted parcels are reviewed before they appear in the public catalog.',
        textAlign: TextAlign.center,
        style: KsnText.labelSm.variant,
      ),
    ];
  }

  List<Widget> _photosStep(bool editing) {
    final pin = _pinPoint;
    final percent = _readinessPercent;
    final locationLabel = _city.isEmpty
        ? 'Negros Oriental'
        : _barangay.text.trim().isEmpty
        ? _city
        : '${_barangay.text.trim()}, $_city';
    return [
      Text(
        'PHOTOS & PIN',
        style: KsnText.labelSm.variant.weight(FontWeight.w700),
      ),
      const SizedBox(height: 6),
      Text.rich(
        TextSpan(
          children: [
            const TextSpan(text: 'Show the lot and '),
            TextSpan(
              text: 'pin it.',
              style: KsnText.headlineMd
                  .colored(KsnColors.primary)
                  .copyWith(fontStyle: FontStyle.italic),
            ),
          ],
        ),
        style: KsnText.headlineMd,
      ),
      const SizedBox(height: 18),
      Row(
        children: [
          Expanded(
            child: Text(
              'Lot photos (${_images.length} of $kListingMaxPhotos)',
              style: KsnText.labelMd.variant,
            ),
          ),
          Text('Tap to set cover', style: KsnText.labelSm.variant),
        ],
      ),
      const SizedBox(height: 8),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 4 / 3,
        children: [
          for (var i = 0; i < _images.length; i++)
            _PhotoTile(
              key: ValueKey('listing-photo-$i'),
              url: _images[i],
              cover: i == 0,
              onTap: i == 0
                  ? null
                  : () => setState(() {
                      final picked = _images.removeAt(i);
                      _images.insert(0, picked);
                    }),
            ),
          if (_images.length < kListingMaxPhotos)
            _AddPhotoTile(
              key: const ValueKey('listing-add-photo'),
              busy: _uploadingPhoto,
              onTap: _addPhotos,
            ),
        ],
      ),
      const SizedBox(height: 18),
      Text('Pin lot location', style: KsnText.labelMd.variant),
      const SizedBox(height: 8),
      _PinPickerMap(
        key: const ValueKey('listing-pin-map'),
        lat: pin.lat,
        lng: pin.lng,
        onTap: (lat, lng) => setState(() {
          _latitude = lat;
          _longitude = lng;
          _pinTouched = true;
        }),
      ),
      const SizedBox(height: 8),
      Text(
        'Pinned: ${pin.lat.toStringAsFixed(4)}° N, ${pin.lng.toStringAsFixed(4)}° E · $locationLabel',
        key: const ValueKey('listing-pin-caption'),
        style: KsnText.labelMd,
      ),
      const SizedBox(height: 2),
      Text(
        'Tap the map to move the pin. Buyers see this exact pin on the catalog map.',
        style: KsnText.labelSm.variant,
      ),
      const SizedBox(height: 18),
      Text('Available utilities & access', style: KsnText.labelMd.variant),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final token in _utilityOptions)
            KsnChip(
              token,
              key: ValueKey('listing-utility-$token'),
              compact: true,
              wrapLabel: true,
              selected: _utilityAccess.contains(token),
              onTap: () => setState(() {
                if (_utilityAccess.contains(token)) {
                  _utilityAccess.remove(token);
                } else {
                  _utilityAccess.add(token);
                }
              }),
            ),
        ],
      ),
      const SizedBox(height: 18),
      KsnCard(
        key: const ValueKey('listing-readiness-card'),
        color: KsnColors.surfaceLow,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Land & document readiness', style: KsnText.titleMd),
                      const SizedBox(height: 2),
                      Text(
                        'Synced to buyer verification checklist',
                        style: KsnText.labelSm.variant,
                      ),
                    ],
                  ),
                ),
                KsnPill(
                  '$percent% Ready',
                  key: const ValueKey('listing-readiness-percent'),
                  bg: KsnColors.primaryContainer,
                  fg: KsnColors.onPrimaryContainer,
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(KsnRadius.full),
              child: LinearProgressIndicator(
                value: percent / 100,
                minHeight: 6,
                backgroundColor: KsnColors.surfaceContainer,
                color: KsnColors.primary,
              ),
            ),
            const SizedBox(height: 12),
            for (final def in kListingDocDefs) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(def.title, style: KsnText.labelLg),
                        Text(
                          _docDetail(def.detail),
                          style: KsnText.labelSm.variant,
                        ),
                        if (_documents[def.id] != null)
                          Text(
                            _documents[def.id]!.name,
                            style: KsnText.labelSm
                                .colored(KsnColors.primary)
                                .weight(FontWeight.w600),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  KsnButton(
                    key: ValueKey('listing-doc-upload-${def.id}'),
                    label: _uploadingDoc == def.id
                        ? 'Uploading...'
                        : _documents[def.id] != null
                        ? 'Replace PDF'
                        : 'Upload PDF',
                    style: KsnButtonStyle.outlined,
                    height: 36,
                    expand: false,
                    onPressed: _uploadingDoc == null
                        ? () => _uploadDoc(def.id)
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
            _ReadinessCheck(
              key: const ValueKey('listing-check-road'),
              label: 'Road right-of-way verified',
              detail: 'Legal barangay or highway access',
              checked: _roadRightOfWay,
              onTap: () => setState(() => _roadRightOfWay = !_roadRightOfWay),
            ),
            const SizedBox(height: 6),
            _ReadinessCheck(
              key: const ValueKey('listing-check-flood'),
              label: 'Flood-free / elevated lot',
              detail: 'Drainage & terrain checked',
              checked: _floodFree,
              onTap: () => setState(() => _floodFree = !_floodFree),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Text(
        editing
            ? 'Changes are saved to your account — listing status stays as it is.'
            : 'Publishing sends this listing to KSN review before it appears in the public catalog.',
        textAlign: TextAlign.center,
        style: KsnText.labelSm.variant,
      ),
    ];
  }
}

class _StepProgress extends StatelessWidget {
  const _StepProgress({required this.step});
  final int step;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 0; i < 2; i++) ...[
        if (i > 0) const SizedBox(width: 6),
        Expanded(
          child: Container(
            key: ValueKey('listing-step-bar-$i'),
            height: 4,
            decoration: BoxDecoration(
              color: i <= step ? KsnColors.primary : KsnColors.surfaceContainer,
              borderRadius: BorderRadius.circular(KsnRadius.full),
            ),
          ),
        ),
      ],
    ],
  );
}

class _PricePerSqmCard extends StatelessWidget {
  const _PricePerSqmCard({required this.pricePerSqm});
  final double? pricePerSqm;

  @override
  Widget build(BuildContext context) => KsnCard(
    key: const ValueKey('listing-price-per-sqm'),
    color: KsnColors.surfaceLow,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    child: Row(
      children: [
        Expanded(
          child: Text('Computed price per sqm', style: KsnText.labelMd.variant),
        ),
        Text(
          pricePerSqm == null
              ? '— / sqm'
              : '${php(pricePerSqm!.round())} / sqm',
          style: KsnText.titleMd.tabular.colored(KsnColors.primary),
        ),
      ],
    ),
  );
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({
    super.key,
    required this.url,
    required this.cover,
    this.onTap,
  });

  final String url;
  final bool cover;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(KsnRadius.md),
        border: Border.all(
          color: cover ? KsnColors.primary : KsnColors.outlineVariant,
          width: cover ? 2 : 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(KsnRadius.md - 2),
        child: Stack(
          fit: StackFit.expand,
          children: [
            KsnImage(url, radius: 0),
            if (cover)
              Positioned(
                left: 6,
                top: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: KsnColors.primary,
                    borderRadius: BorderRadius.circular(KsnRadius.full),
                  ),
                  child: Text(
                    'Cover',
                    style: KsnText.labelSm
                        .colored(KsnColors.onPrimary)
                        .weight(FontWeight.w700),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class _AddPhotoTile extends StatelessWidget {
  const _AddPhotoTile({super.key, required this.busy, required this.onTap});
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: busy ? null : onTap,
    child: Container(
      decoration: BoxDecoration(
        color: KsnColors.surfaceLow,
        borderRadius: BorderRadius.circular(KsnRadius.md),
        border: Border.all(color: KsnColors.outlineVariant),
      ),
      child: Center(
        child: busy
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.add_a_photo_outlined,
                    color: KsnColors.primary,
                  ),
                  const SizedBox(height: 6),
                  Text('Add photo', style: KsnText.labelMd),
                ],
              ),
      ),
    ),
  );
}

class _PinPickerMap extends StatelessWidget {
  const _PinPickerMap({
    super.key,
    required this.lat,
    required this.lng,
    required this.onTap,
  });

  final double lat, lng;
  final void Function(double lat, double lng) onTap;

  @override
  Widget build(BuildContext context) {
    final west = kNegrosOrientalSouthWest.lng;
    final south = kNegrosOrientalSouthWest.lat;
    final east = kNegrosOrientalNorthEast.lng;
    final north = kNegrosOrientalNorthEast.lat;
    final fx = ((lng - west) / (east - west)).clamp(0.0, 1.0).toDouble();
    final fy = ((north - lat) / (north - south)).clamp(0.0, 1.0).toDouble();
    return ClipRRect(
      borderRadius: BorderRadius.circular(KsnRadius.lg),
      child: SizedBox(
        height: 180,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            const height = 180.0;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (details) {
                final dx =
                    details.localPosition.dx.clamp(0.0, width).toDouble() /
                    width;
                final dy =
                    details.localPosition.dy.clamp(0.0, height).toDouble() /
                    height;
                final nextLng = west + dx * (east - west);
                final nextLat = north - dy * (north - south);
                onTap(nextLat, nextLng);
              },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(Assets.terrainMap, fit: BoxFit.cover),
                  Container(color: Colors.black.withValues(alpha: 0.08)),
                  Positioned(
                    left: (fx * width - 18).clamp(0.0, width - 36).toDouble(),
                    top: (fy * height - 34).clamp(0.0, height - 36).toDouble(),
                    child: const Icon(
                      Icons.location_on,
                      size: 36,
                      color: KsnColors.primary,
                      shadows: [Shadow(blurRadius: 6, color: Colors.white)],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ReadinessCheck extends StatelessWidget {
  const _ReadinessCheck({
    super.key,
    required this.label,
    required this.detail,
    required this.checked,
    required this.onTap,
  });

  final String label, detail;
  final bool checked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(KsnRadius.sm),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(
            checked ? Icons.check_box : Icons.check_box_outline_blank,
            color: checked ? KsnColors.primary : KsnColors.outline,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: KsnText.labelLg),
                Text(detail, style: KsnText.labelSm.variant),
              ],
            ),
          ),
        ],
      ),
    ),
  );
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

// ───────────────────────── Listing published ─────────────────────────

class ListingPublishedScreen extends ConsumerWidget {
  const ListingPublishedScreen({super.key, this.lotId});
  final String? lotId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = lotId?.trim() ?? '';
    final listing = id.isEmpty ? null : ref.watch(agentListingByIdProvider(id));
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
            'Listing submitted for review',
            textAlign: TextAlign.center,
            style: KsnText.headlineSm,
          ),
          const SizedBox(height: 8),
          Text(
            'We are verifying your TCT copy. Your lot will go live to Negros buyers shortly.',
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
          if (listing != null) ...[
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
            child: Text(
              'Back to Agent Dashboard',
              style: KsnText.labelLg.variant,
            ),
          ),
        ],
      ),
    );
  }
}
