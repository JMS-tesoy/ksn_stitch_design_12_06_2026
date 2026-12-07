import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/mock_data.dart';
import '../../models/models.dart';
import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_map.dart';
import '../../widgets/ksn_widgets.dart';
import '../buyer/buyer_account.dart' show LotSummary;

/// Monthly amortization for a loan at an annual percentage rate.
double amortization(double principal, double annualPct, int years) {
  final r = annualPct / 100 / 12;
  final n = years * 12;
  return principal * r / (1 - math.pow(1 + r, -n));
}

const _captions = [
  ('Lot Frontage', 'Frontage along Brgy. Guinhalaran paved barangay road, Silay City.'),
  ('Aerial View', 'Aerial view of the lot and the surrounding greenery.'),
  ('Neighborhood', 'Nearby residential lots and barangay road access.'),
  ('Highland Outlook', 'Open terrain with a clear view of the highlands.'),
  ('Location Map', 'Geotagged lot plan within Negros Occidental.'),
];

// ───────────────────────── Property details ─────────────────────────

class PropertyDetailsScreen extends ConsumerStatefulWidget {
  const PropertyDetailsScreen({super.key, required this.lotId, this.initialTab = 0});
  final String lotId;
  final int initialTab;
  @override
  ConsumerState<PropertyDetailsScreen> createState() => _PropertyDetailsScreenState();
}

class _PropertyDetailsScreenState extends ConsumerState<PropertyDetailsScreen> {
  late int _tab = widget.initialTab;
  int _payTerm = 0;

  LotListing get lot => lotById(widget.lotId);

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(savedLotsProvider).contains(lot.id);
    final photos = lot.photos.length >= 5 ? lot.photos : [...lot.photos, ...lots.map((l) => l.cover).where((p) => !lot.photos.contains(p))].take(5).toList();
    return Scaffold(
      body: Column(children: [
        Expanded(
          child: ListView(padding: EdgeInsets.zero, children: [
            if (_tab == 0) _hero(context, saved, photos) else _compactHeader(context, saved),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (_tab == 0) ...[
                  const SizedBox(height: 16),
                  Row(children: [
                    KsnPill.sand('For Sale'),
                    const SizedBox(width: 8),
                    Text('Listed 2 days ago', style: KsnText.labelMd.variant),
                  ]),
                  const SizedBox(height: 8),
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(php(lot.pricePhp), style: KsnText.headlineLg.tabular.colored(KsnColors.primary)),
                    const SizedBox(width: 8),
                    Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('${php(lot.pricePerSqm)} / sqm', style: KsnText.labelMd.variant.tabular)),
                  ]),
                  const SizedBox(height: 4),
                  Text(lot.title, style: KsnText.headlineSm),
                  const SizedBox(height: 6),
                  Row(children: [
                    const Icon(Icons.location_on_outlined, size: 18, color: KsnColors.onSurfaceVariant),
                    const SizedBox(width: 4),
                    Expanded(child: Text('${lot.locationLine}, ${lot.province}', style: KsnText.bodyMd.variant)),
                  ]),
                  const SizedBox(height: 16),
                ],
                _tabs(),
                const SizedBox(height: 20),
                if (_tab == 0) _overview(),
                if (_tab == 1) _landPayment(),
                if (_tab == 2) _agentSimilar(),
                const SizedBox(height: 24),
              ]),
            ),
          ]),
        ),
        Container(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + MediaQuery.of(context).padding.bottom),
          decoration: const BoxDecoration(color: KsnColors.surface, border: Border(top: BorderSide(color: KsnColors.outlineVariant))),
          child: Row(children: [
            Expanded(child: KsnButton(label: 'Schedule Site Visit', onPressed: () => context.push('/property/${lot.id}/schedule-visit'))),
            const SizedBox(width: 12),
            Expanded(child: KsnButton(label: 'Contact Agent', style: KsnButtonStyle.outlined, onPressed: () => context.push('/property/${lot.id}/inquiry'))),
          ]),
        ),
      ]),
    );
  }

  Widget _hero(BuildContext context, bool saved, List<String> photos) => Column(children: [
        SizedBox(
          height: 300,
          child: Stack(fit: StackFit.expand, children: [
            Image.asset(lot.cover, fit: BoxFit.cover),
            Container(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.center, colors: [Colors.black.withValues(alpha: .35), Colors.transparent]))),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Row(children: [
                    KsnIconButton(Icons.arrow_back, filled: true, onTap: () => context.pop()),
                    const Spacer(),
                    KsnIconButton(Icons.share_outlined, filled: true, onTap: () => showKsnToast(context, 'Link copied')),
                    const SizedBox(width: 8),
                    KsnIconButton(saved ? Icons.favorite : Icons.favorite_border, filled: true, color: saved ? KsnColors.primary : null, onTap: () => ref.read(savedLotsProvider.notifier).toggle(lot.id)),
                  ]),
                ),
              ),
            ),
            Positioned(
              right: 16,
              bottom: 16,
              child: GestureDetector(
                onTap: () => context.push('/property/${lot.id}/gallery'),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: .65), borderRadius: BorderRadius.circular(KsnRadius.full)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.photo_library_outlined, size: 16, color: Colors.white),
                    const SizedBox(width: 6),
                    Text('1 / 5 · View all', style: KsnText.labelMd.colored(Colors.white)),
                  ]),
                ),
              ),
            ),
          ]),
        ),
        SizedBox(
          height: 72,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            itemCount: photos.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (c, i) => GestureDetector(
              onTap: () => context.push('/property/${lot.id}/gallery'),
              child: Container(
                width: 88,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(KsnRadius.sm), border: Border.all(color: i == 0 ? KsnColors.primary : KsnColors.outlineVariant, width: i == 0 ? 2 : 1)),
                clipBehavior: Clip.antiAlias,
                child: Image.asset(photos[i], fit: BoxFit.cover),
              ),
            ),
          ),
        ),
      ]);

  Widget _compactHeader(BuildContext context, bool saved) => SafeArea(
        bottom: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: Row(children: [
            KsnIconButton(Icons.arrow_back, onTap: () => setState(() => _tab = 0)),
            const SizedBox(width: 4),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${php(lot.pricePhp)} · ${sqm(lot.areaSqm)}', style: KsnText.headlineSm.tabular),
                Text(lot.locationLine, style: KsnText.labelMd.variant),
              ]),
            ),
            KsnIconButton(Icons.share_outlined, onTap: () => showKsnToast(context, 'Link copied')),
            KsnIconButton(saved ? Icons.favorite : Icons.favorite_border, color: saved ? KsnColors.primary : null, onTap: () => ref.read(savedLotsProvider.notifier).toggle(lot.id)),
          ]),
        ),
      );

  Widget _tabs() => KsnTabBarLite(tabs: const ['Overview', 'Land & Payment', 'Agent & Similar'], index: _tab, onChanged: (i) => setState(() => _tab = i));

  Widget _overview() {
    final specs = [
      (Icons.square_foot, 'Lot Area', sqm(lot.areaSqm)),
      (Icons.home_work_outlined, 'Zoning', switch (lot.zoning) { Zoning.residential => 'Residential', Zoning.agricultural => 'Agricultural', Zoning.coastal => 'Coastal', Zoning.commercial => 'Commercial' }),
      (Icons.verified_outlined, 'Title Status', titleKind(lot)),
      (Icons.add_road, 'Access', 'Paved Road'),
    ];
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.9,
      children: [
        for (final s in specs)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: KsnColors.surfaceLow, borderRadius: BorderRadius.circular(KsnRadius.lg), border: Border.all(color: KsnColors.outlineVariant)),
            child: Row(children: [
              Icon(s.$1, size: 24, color: KsnColors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.$2, style: KsnText.labelSm.variant),
                  Text(s.$3, style: KsnText.titleMd.copyWith(fontSize: 15).tabular, maxLines: 1, overflow: TextOverflow.ellipsis),
                ]),
              ),
            ]),
          ),
      ],
    );
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 2, child: Text(k, style: KsnText.bodyMd.variant)),
          Expanded(flex: 3, child: Text(v, textAlign: TextAlign.right, style: KsnText.labelLg.copyWith(fontSize: 14))),
        ]),
      );

  Widget _landPayment() {
    final desc = lot.description.isEmpty ? lots.first.description : lot.description;
    final dp = (lot.pricePhp * .2).round();
    final monthly = amortization((lot.pricePhp - dp).toDouble(), 6.25, 15);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Description', style: KsnText.headlineSm),
      const SizedBox(height: 8),
      Text(desc, style: KsnText.bodyMd.variant),
      const SizedBox(height: 24),
      Text('Land information', style: KsnText.headlineSm),
      const SizedBox(height: 8),
      KsnCard(
        color: KsnColors.surfaceLow,
        child: Column(children: [
          _kv('Title type', lot.titleStatus == TitleStatus.taxDec ? 'Tax Declaration' : 'TCT (Clean Title)'),
          _kv('Zoning', lot.zoning.name[0].toUpperCase() + lot.zoning.name.substring(1)),
          _kv('Terrain', 'Flat, elevated'),
          _kv('Nearby landmarks', 'Bacolod-Silay Airport (8m)'),
          _kv('Utilities', 'Water & Electricity ready'),
        ]),
      ),
      const SizedBox(height: 24),
      Text('Verified documents', style: KsnText.headlineSm),
      const SizedBox(height: 8),
      for (final (icon, label, status) in [
        (Icons.verified_user_outlined, 'Clean TCT / OCT', 'Verified'),
        (Icons.receipt_long_outlined, 'Tax Declaration (2026)', 'Updated'),
        (Icons.map_outlined, 'Geotagged Lot Plan', 'Surveyed'),
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: KsnCard(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Icon(icon, size: 22, color: KsnColors.primary),
              const SizedBox(width: 12),
              Expanded(child: Text(label, style: KsnText.titleMd.copyWith(fontSize: 15))),
              KsnPill(status, icon: Icons.check_circle),
            ]),
          ),
        ),
      const SizedBox(height: 8),
      KsnCard(
        color: KsnColors.surfaceLow,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('Watermarked TCT Summary', style: KsnText.titleMd.copyWith(fontSize: 15))),
            const KsnPill('Privacy masked', icon: Icons.lock_outline),
          ]),
          const SizedBox(height: 8),
          _kv('Title Number', 'T-142-•••••89'),
          _kv('Registry of Deeds', 'Silay City'),
          _kv('Encumbrances', 'None (Clean)'),
          _kv('Tax Clearance', 'Paid thru 2026'),
          const SizedBox(height: 4),
          KsnButton(label: 'Preview TCT', style: KsnButtonStyle.outlined, height: 44, icon: Icons.visibility_outlined, onPressed: () => showKsnToast(context, 'Watermarked preview opens here')),
        ]),
      ),
      const SizedBox(height: 24),
      KsnSectionHeader('Lot location', action: 'Open in Maps', onAction: () => context.go('/buyer/map')),
      const SizedBox(height: 12),
      Container(
        height: 160,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(KsnRadius.lg), border: Border.all(color: KsnColors.outlineVariant)),
        clipBehavior: Clip.antiAlias,
        child: KsnMapCanvas(singlePinId: lotPinPositions.containsKey(lot.id) ? lot.id : 'silay-500'),
      ),
      const SizedBox(height: 24),
      Text('Payment terms & estimate', style: KsnText.headlineSm),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (var i = 0; i < 3; i++)
          KsnChip(['Spot Cash (5% off)', 'Bank Financing', 'In-House Installment'][i], selected: _payTerm == i, onTap: () => setState(() => _payTerm = i)),
      ]),
      const SizedBox(height: 12),
      KsnCard(
        color: KsnColors.surfaceLow,
        child: Column(children: [
          _kv('Est. monthly amortization', '${php(monthly.round())} / mo'),
          _kv('20% Downpayment', php(dp)),
          _kv('Loan Term (Pag-IBIG)', '15 yrs @ 6.25%'),
        ]),
      ),
      const SizedBox(height: 12),
      KsnButton(label: 'Open Pag-IBIG & Bank Calculator', icon: Icons.calculate_outlined, style: KsnButtonStyle.tonal, onPressed: () => context.push('/loan-calculator?lot=${lot.id}')),
      const SizedBox(height: 16),
      KsnCard(
        color: KsnColors.primaryContainer.withValues(alpha: .35),
        borderColor: KsnColors.primaryContainer,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.verified_user_outlined, color: KsnColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Reserve via KSN Escrow', style: KsnText.titleMd.copyWith(fontSize: 15)),
                Text('7-day refundable hold · Deducted from downpayment', style: KsnText.labelMd.variant),
              ]),
            ),
            Text('₱20,000', style: KsnText.titleMd.tabular.colored(KsnColors.primary)),
          ]),
          const SizedBox(height: 12),
          KsnButton(label: 'Reserve Lot Now', icon: Icons.lock_outline, onPressed: () => context.push('/property/${lot.id}/reserve')),
        ]),
      ),
    ]);
  }

  Widget _agentSimilar() {
    final similar = lots.where((l) => l.id != lot.id).take(2).toList();
    final team = agents;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Listing agent team', style: KsnText.headlineSm),
      const SizedBox(height: 12),
      KsnCard(
        child: Column(children: [
          Row(children: [
            SizedBox(
              width: 40.0 * team.length - 16.0 * (team.length - 1) + 8,
              height: 48,
              child: Stack(children: [
                for (var i = 0; i < team.length; i++)
                  Positioned(
                    left: i * 28.0,
                    child: Container(
                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                      child: KsnAvatar(asset: team[i].avatarAsset, size: 44),
                    ),
                  ),
              ]),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text('Silay Realty Group', style: KsnText.titleMd, overflow: TextOverflow.ellipsis)),
                  const SizedBox(width: 4),
                  const Icon(Icons.verified, size: 18, color: KsnColors.primary),
                ]),
                Text('Clarisse, Marco & Rafael · PRC #002481', style: KsnText.labelSm.variant),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('Typically replies within 15 mins', style: KsnText.labelMd.variant),
            Text('31 active lots', style: KsnText.labelMd.colored(KsnColors.primary)),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: KsnButton(label: 'Call', icon: Icons.call_outlined, style: KsnButtonStyle.outlined, height: 44, onPressed: () => showKsnToast(context, 'Calling Silay Realty Group…'))),
            const SizedBox(width: 8),
            Expanded(child: KsnButton(label: 'Message', icon: Icons.chat_bubble_outline, style: KsnButtonStyle.outlined, height: 44, onPressed: () => context.go('/buyer/messages'))),
            const SizedBox(width: 8),
            Expanded(child: KsnButton(label: 'Viewing', icon: Icons.calendar_today_outlined, height: 44, onPressed: () => context.push('/property/${lot.id}/schedule-visit'))),
          ]),
        ]),
      ),
      const SizedBox(height: 24),
      KsnSectionHeader('Similar lots nearby', action: 'See all', onAction: () => context.push('/results')),
      const SizedBox(height: 12),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < similar.length; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(
            child: GestureDetector(
              onTap: () => context.push('/property/${similar[i].id}'),
              child: Container(
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(KsnRadius.lg), border: Border.all(color: KsnColors.outlineVariant)),
                clipBehavior: Clip.antiAlias,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  AspectRatio(aspectRatio: 4 / 3, child: Stack(fit: StackFit.expand, children: [
                    Image.asset(similar[i].cover, fit: BoxFit.cover),
                    Positioned(left: 8, top: 8, child: KsnPill(similar[i].tag ?? 'Clean Title', icon: Icons.verified)),
                  ])),
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(php(similar[i].pricePhp), style: KsnText.titleMd.tabular.colored(KsnColors.primary)),
                      Text('${sqm(similar[i].areaSqm)} · ${php(similar[i].pricePerSqm)}/sqm', style: KsnText.labelSm.variant.tabular),
                      Text(similar[i].locationLine, style: KsnText.labelSm.variant, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        ],
      ]),
    ]);
  }
}

// ───────────────────────── Photo gallery ─────────────────────────

class PhotoGalleryScreen extends StatefulWidget {
  const PhotoGalleryScreen({super.key, required this.lotId});
  final String lotId;
  @override
  State<PhotoGalleryScreen> createState() => _PhotoGalleryScreenState();
}

class _PhotoGalleryScreenState extends State<PhotoGalleryScreen> {
  int _i = 0;

  @override
  Widget build(BuildContext context) {
    final lot = lotById(widget.lotId);
    final photos = [...lot.photos, ...lots.map((l) => l.cover).where((p) => !lot.photos.contains(p))].take(5).toList();
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(children: [
              KsnIconButton(Icons.arrow_back, color: Colors.white, onTap: () => context.pop()),
              Expanded(child: Center(child: Text('${_i + 1} / ${photos.length}', style: KsnText.titleMd.colored(Colors.white)))),
              KsnIconButton(Icons.favorite_border, color: Colors.white, onTap: () => showKsnToast(context, 'Saved to your lots')),
            ]),
          ),
          Expanded(
            child: Stack(alignment: Alignment.center, children: [
              PageView.builder(
                itemCount: photos.length,
                controller: PageController(initialPage: _i),
                onPageChanged: (v) => setState(() => _i = v),
                itemBuilder: (_, i) => InteractiveViewer(child: Image.asset(photos[i], fit: BoxFit.contain)),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_captions[_i % _captions.length].$1, style: KsnText.headlineSm.colored(Colors.white)),
                Text(_captions[_i % _captions.length].$2, style: KsnText.bodyMd.colored(Colors.white70)),
              ]),
            ),
          ),
          SizedBox(
            height: 64,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: photos.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (c, i) => GestureDetector(
                onTap: () => setState(() => _i = i),
                child: Container(
                  width: 80,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(KsnRadius.sm), border: Border.all(color: i == _i ? Colors.white : Colors.transparent, width: 2)),
                  clipBehavior: Clip.antiAlias,
                  child: Image.asset(photos[i], fit: BoxFit.cover),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(php(lot.pricePhp), style: KsnText.headlineSm.tabular.colored(Colors.white)),
                  Text('${sqm(lot.areaSqm)} · ${lot.cityShort}', style: KsnText.labelMd.colored(Colors.white70)),
                ]),
              ),
              SizedBox(width: 160, child: KsnButton(label: 'Schedule Visit', onPressed: () => context.push('/property/${lot.id}/schedule-visit'))),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ───────────────────────── Loan calculator ─────────────────────────

class LoanCalculatorScreen extends StatefulWidget {
  const LoanCalculatorScreen({super.key, required this.lotId});
  final String lotId;
  @override
  State<LoanCalculatorScreen> createState() => _LoanCalculatorScreenState();
}

class _LoanCalculatorScreenState extends State<LoanCalculatorScreen> {
  int _financing = 0;
  int _dp = 20;
  int _years = 15;

  @override
  Widget build(BuildContext context) {
    final lot = lotById(widget.lotId);
    final rate = _financing == 0 ? 6.25 : 7.5;
    final dp = (lot.pricePhp * _dp / 100).round();
    final loan = lot.pricePhp - dp;
    final monthly = amortization(loan.toDouble(), rate, _years).round();
    final label = _financing == 0 ? 'Pag-IBIG' : 'Bank Loan';

    Widget group(String title, Widget child) => Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: KsnText.titleMd), const SizedBox(height: 8), child]),
        );

    return KsnPage(
      title: 'Loan calculator',
      onBack: () => context.pop(),
      bottom: Row(children: [
        Expanded(child: KsnButton(label: 'Schedule site visit', onPressed: () => context.push('/property/${lot.id}/schedule-visit'))),
        const SizedBox(width: 12),
        Expanded(child: KsnButton(label: 'Ask about financing', style: KsnButtonStyle.outlined, onPressed: () => context.push('/property/${lot.id}/inquiry'))),
      ]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        KsnCard(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            KsnImage(lot.cover, radius: KsnRadius.md, width: 64, height: 64),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${sqm(lot.areaSqm)} ${lot.zoning == Zoning.agricultural ? 'Agricultural' : 'Residential'} Lot', style: KsnText.labelMd.variant),
                Text(php(lot.pricePhp), style: KsnText.headlineSm.tabular.colored(KsnColors.primary)),
                Text(lot.locationLine, style: KsnText.labelSm.variant),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 20),
        group('Financing option', Wrap(spacing: 8, children: [
          KsnChip('Pag-IBIG · 6.25%', selected: _financing == 0, onTap: () => setState(() => _financing = 0)),
          KsnChip('Bank Loan · 7.50%', selected: _financing == 1, onTap: () => setState(() => _financing = 1)),
        ])),
        group('Downpayment', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${php(dp)} ($_dp%)', style: KsnText.headlineSm.tabular),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [for (final p in [20, 30, 40]) KsnChip('$p%', selected: _dp == p, onTap: () => setState(() => _dp = p))]),
        ])),
        group('Loan term', Wrap(spacing: 8, children: [for (final y in [5, 10, 15, 20]) KsnChip('$y yrs', selected: _years == y, onTap: () => setState(() => _years = y))])),
        KsnCard(
          color: KsnColors.primary,
          borderColor: KsnColors.primary,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Estimated monthly amortization', style: KsnText.labelMd.colored(KsnColors.primaryContainer)),
            const SizedBox(height: 4),
            Text.rich(TextSpan(children: [
              TextSpan(text: php(monthly), style: KsnText.displayMobile.tabular.onPrimary),
              TextSpan(text: ' / mo', style: KsnText.titleMd.colored(KsnColors.primaryContainer)),
            ])),
            const SizedBox(height: 12),
            _row('Loanable amount', php(loan)),
            _row('Interest rate', '$label (${rate.toStringAsFixed(2)}% p.a.)'),
            _row('Est. required income', '${php(monthly * 3)} / mo'),
          ]),
        ),
      ]),
    );
  }

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(k, style: KsnText.bodyMd.colored(Colors.white70)),
          Text(v, style: KsnText.labelLg.tabular.onPrimary),
        ]),
      );
}

// ───────────────────────── Send inquiry ─────────────────────────

class SendInquiryScreen extends StatefulWidget {
  const SendInquiryScreen({super.key, required this.lotId});
  final String lotId;
  @override
  State<SendInquiryScreen> createState() => _SendInquiryScreenState();
}

class _SendInquiryScreenState extends State<SendInquiryScreen> {
  int _contact = 0;

  @override
  Widget build(BuildContext context) {
    final lot = lotById(widget.lotId);
    final agent = agentById(lot.agentId);
    return KsnPage(
      title: 'Send inquiry',
      onBack: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/property/${lot.id}');
        }
      },
      bottom: KsnButton(label: 'Send inquiry', onPressed: () {
        showKsnToast(context, 'Inquiry sent to ${agent.name.split(' ').first}');
        context.go('/buyer/messages');
      }),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        KsnCard(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            KsnImage(lot.cover, radius: KsnRadius.md, width: 64, height: 64),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${php(lot.pricePhp)} · ${sqm(lot.areaSqm)}', style: KsnText.titleMd.tabular),
                Text(lot.locationLine, style: KsnText.labelMd.variant),
                Text(lot.agentId == 'a-clarisse' ? 'Silay Realty Group' : agent.agency, style: KsnText.labelSm.colored(KsnColors.primary)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 20),
        const KsnTextField(label: 'Full name', initialValue: 'Juan Dela Cruz'),
        const SizedBox(height: 16),
        const KsnTextField(label: 'Phone number', initialValue: '+63 917 555 0148', keyboardType: TextInputType.phone),
        const SizedBox(height: 16),
        KsnTextField(
          label: 'Message',
          maxLines: 5,
          initialValue: "Hi ${agent.name.split(' ').first}, I'm interested in the ${sqm(lot.areaSqm)} ${lot.zoning == Zoning.agricultural ? 'agricultural' : 'residential'} lot in Brgy. ${lot.barangay}, ${lot.municipality}. Is the TCT copy available for review?",
        ),
        const SizedBox(height: 16),
        Text('Preferred contact method', style: KsnText.labelMd.variant),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 3.2,
          children: [
            for (final (i, icon, label) in [
              (0, Icons.chat_bubble_outline, 'In-app chat'),
              (1, Icons.sms_outlined, 'SMS'),
              (2, Icons.call_outlined, 'Phone call'),
              (3, Icons.forum_outlined, 'WhatsApp'),
            ])
              GestureDetector(
                onTap: () => setState(() => _contact = i),
                child: AnimatedContainer(
                  duration: KsnMotion.state,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: _contact == i ? KsnColors.primaryContainer.withValues(alpha: .35) : KsnColors.surface,
                    borderRadius: BorderRadius.circular(KsnRadius.md),
                    border: Border.all(color: _contact == i ? KsnColors.primary : KsnColors.outlineVariant, width: _contact == i ? 2 : 1),
                  ),
                  child: Row(children: [
                    Icon(icon, size: 20, color: _contact == i ? KsnColors.primary : KsnColors.onSurfaceVariant),
                    const SizedBox(width: 8),
                    Text(label, style: KsnText.labelMd.colored(_contact == i ? KsnColors.primary : KsnColors.onSurface)),
                  ]),
                ),
              ),
          ],
        ),
      ]),
    );
  }
}

// ───────────────────────── Schedule site visit ─────────────────────────

class ScheduleVisitScreen extends StatefulWidget {
  const ScheduleVisitScreen({super.key, required this.lotId});
  final String lotId;
  @override
  State<ScheduleVisitScreen> createState() => _ScheduleVisitScreenState();
}

class _ScheduleVisitScreenState extends State<ScheduleVisitScreen> {
  static const _months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  static const _slots = ['9:00 AM', '10:30 AM', '1:30 PM', '3:00 PM', '4:30 PM'];
  final _today = DateTime(2026, 12, 6);
  DateTime _month = DateTime(2026, 12);
  DateTime _selected = DateTime(2026, 12, 9);
  String _slot = '10:30 AM';

  @override
  Widget build(BuildContext context) {
    final lot = lotById(widget.lotId);
    final agent = agentById(lot.agentId);
    final first = DateTime(_month.year, _month.month, 1);
    final days = DateUtils.getDaysInMonth(_month.year, _month.month);
    final lead = first.weekday % 7;
    return KsnPage(
      title: 'Schedule site visit',
      onBack: () => context.pop(),
      bottom: KsnButton(label: 'Confirm site visit', onPressed: () {
        final d = '${_selected.year}-${_selected.month}-${_selected.day}';
        context.go('/booking-confirmation?lot=${lot.id}&date=$d&time=${Uri.encodeComponent(_slot)}');
      }),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(lot.locationLine, style: KsnText.titleMd),
        Text('${sqm(lot.areaSqm)} · ${lot.agentId == 'a-clarisse' ? 'Silay Realty Group' : agent.agency}', style: KsnText.labelMd.variant),
        Text(php(lot.pricePhp), style: KsnText.headlineSm.tabular.colored(KsnColors.primary)),
        const SizedBox(height: 20),
        Row(children: [
          Expanded(child: Text('${_months[_month.month - 1]} ${_month.year}', style: KsnText.headlineSm)),
          KsnIconButton(Icons.chevron_left, filled: true, size: 36, onTap: () => setState(() => _month = DateTime(_month.year, _month.month - 1))),
          const SizedBox(width: 8),
          KsnIconButton(Icons.chevron_right, filled: true, size: 36, onTap: () => setState(() => _month = DateTime(_month.year, _month.month + 1))),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          for (final d in ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'])
            Expanded(child: Center(child: Text(d, style: KsnText.labelSm.variant))),
        ]),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
          children: [
            for (var i = 0; i < lead; i++) const SizedBox.shrink(),
            for (var d = 1; d <= days; d++) _day(DateTime(_month.year, _month.month, d)),
          ],
        ),
        const SizedBox(height: 20),
        Text('Available time slots', style: KsnText.titleMd),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final s in _slots) KsnChip(s, selected: _slot == s, onTap: () => setState(() => _slot = s))]),
      ]),
    );
  }

  Widget _day(DateTime d) {
    final past = d.isBefore(_today.add(const Duration(days: 1)));
    final sel = DateUtils.isSameDay(d, _selected);
    return GestureDetector(
      onTap: past ? null : () => setState(() => _selected = d),
      child: AnimatedContainer(
        duration: KsnMotion.state,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: sel ? KsnColors.primary : Colors.transparent, borderRadius: BorderRadius.circular(KsnRadius.md)),
        child: Text('${d.day}', style: KsnText.labelLg.tabular.colored(sel ? Colors.white : past ? KsnColors.outlineVariant : KsnColors.onSurface)),
      ),
    );
  }
}

class BookingConfirmationScreen extends StatelessWidget {
  const BookingConfirmationScreen({super.key, required this.lotId, required this.date, required this.time});
  final String lotId, date, time;

  static const _dow = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _mon = ['', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  @override
  Widget build(BuildContext context) {
    final lot = lotById(lotId);
    final agent = agentById(lot.agentId);
    final p = date.split('-').map(int.tryParse).toList();
    final dt = p.length == 3 && !p.contains(null) ? DateTime(p[0]!, p[1]!, p[2]!) : DateTime(2026, 12, 9);
    final dateLabel = '${_dow[dt.weekday - 1]}, ${_mon[dt.month]} ${dt.day}, ${dt.year}';
    Widget kv(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(k, style: KsnText.bodyMd.variant), Text(v, style: KsnText.labelLg)]),
        );
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(children: [
                  const SizedBox(height: 24),
                  Container(width: 72, height: 72, decoration: const BoxDecoration(color: KsnColors.primary, shape: BoxShape.circle), child: const Icon(Icons.check, size: 40, color: Colors.white)),
                  const SizedBox(height: 20),
                  Text('Site visit confirmed!', style: KsnText.headlineMd),
                  const SizedBox(height: 8),
                  Text('${agent.name} from ${agent.id == 'a-clarisse' ? 'Silay Realty Group' : agent.agency} will meet you at the property.', textAlign: TextAlign.center, style: KsnText.bodyMd.variant),
                  const SizedBox(height: 24),
                  KsnCard(
                    color: KsnColors.surfaceLow,
                    child: Column(children: [
                      LotSummary(lot: lot),
                      const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: KsnDivider()),
                      kv('Date', dateLabel),
                      kv('Time', Uri.decodeComponent(time)),
                      kv('Agent', agent.name),
                    ]),
                  ),
                ]),
              ),
            ),
            KsnButton(label: 'Message Agent', icon: Icons.chat_bubble_outline, onPressed: () => context.go('/buyer/messages')),
            const SizedBox(height: 8),
            KsnButton(label: 'My Site Visits', icon: Icons.event_available_outlined, style: KsnButtonStyle.outlined, onPressed: () => context.push('/profile/visits')),
            TextButton(onPressed: () => context.go('/buyer/home'), child: Text('Back to home', style: KsnText.labelLg.variant)),
          ]),
        ),
      ),
    );
  }
}

// ───────────────────────── Reserve lot ─────────────────────────

class ReserveCheckoutScreen extends StatefulWidget {
  const ReserveCheckoutScreen({super.key, required this.lotId});
  final String lotId;
  @override
  State<ReserveCheckoutScreen> createState() => _ReserveCheckoutScreenState();
}

class _ReserveCheckoutScreenState extends State<ReserveCheckoutScreen> {
  int _method = 0;
  static const _methods = ['GCash', 'Maya', 'InstaPay / Bank', 'Debit / Credit Card'];
  static const _icons = [Icons.account_balance_wallet_outlined, Icons.account_balance_wallet_outlined, Icons.account_balance_outlined, Icons.credit_card];

  @override
  Widget build(BuildContext context) {
    final lot = lotById(widget.lotId);
    Widget kv(String k, String v, {bool bold = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(k, style: bold ? KsnText.titleMd : KsnText.bodyMd.variant),
            Text(v, style: (bold ? KsnText.headlineSm : KsnText.labelLg).tabular),
          ]),
        );
    return KsnPage(
      title: 'Reserve lot',
      onBack: () => context.pop(),
      bottom: KsnButton(label: 'Pay ₱20,000 via ${_methods[_method].split(' ').first}', icon: Icons.lock_outline, onPressed: () => context.go('/reservation-confirmed?lot=${lot.id}')),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        KsnCard(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            KsnImage(lot.cover, radius: KsnRadius.md, width: 72, height: 72),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${sqm(lot.areaSqm)} · ${lot.titleStatus == TitleStatus.taxDec ? 'Tax Declaration' : 'Clean Title (TCT)'}', style: KsnText.labelMd.variant),
                Text(php(lot.pricePhp), style: KsnText.headlineSm.tabular.colored(KsnColors.primary)),
                Text(lot.locationLine, style: KsnText.labelSm.variant),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        KsnCard(
          color: KsnColors.primaryContainer.withValues(alpha: .35),
          borderColor: KsnColors.primaryContainer,
          child: Row(children: [
            const Icon(Icons.verified_user_outlined, color: KsnColors.primary),
            const SizedBox(width: 12),
            Expanded(child: Text('KSN Escrow Hold', style: KsnText.titleMd)),
            const KsnPill('7-Day Hold'),
          ]),
        ),
        const SizedBox(height: 16),
        kv('Refundable reservation fee', '₱20,000'),
        kv('Platform escrow fee', '₱0 (Free)'),
        const KsnDivider(),
        kv('Total due now', '₱20,000', bold: true),
        const SizedBox(height: 8),
        Text('100% refundable within 7 days if TCT or tax clearance fails verification. Deducted from your downpayment upon signing.', style: KsnText.labelMd.variant),
        const SizedBox(height: 24),
        Text('Select payment method', style: KsnText.headlineSm),
        const SizedBox(height: 12),
        for (var i = 0; i < _methods.length; i++) ...[
          GestureDetector(
            onTap: () => setState(() => _method = i),
            child: AnimatedContainer(
              duration: KsnMotion.state,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _method == i ? KsnColors.primaryContainer.withValues(alpha: .35) : KsnColors.surface,
                borderRadius: BorderRadius.circular(KsnRadius.md),
                border: Border.all(color: _method == i ? KsnColors.primary : KsnColors.outlineVariant, width: _method == i ? 2 : 1),
              ),
              child: Row(children: [
                Icon(_icons[i], color: KsnColors.primary),
                const SizedBox(width: 12),
                Expanded(child: Text(_methods[i], style: KsnText.titleMd.copyWith(fontSize: 15))),
                Icon(_method == i ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: _method == i ? KsnColors.primary : KsnColors.outline),
              ]),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ]),
    );
  }
}

class ReservationConfirmedScreen extends StatelessWidget {
  const ReservationConfirmedScreen({super.key, required this.lotId});
  final String lotId;

  @override
  Widget build(BuildContext context) {
    final lot = lotById(lotId);
    final agent = agentById(lot.agentId);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(children: [
                  const SizedBox(height: 24),
                  Container(width: 72, height: 72, decoration: const BoxDecoration(color: KsnColors.primaryContainer, shape: BoxShape.circle), child: const Icon(Icons.verified_user, size: 36, color: KsnColors.primary)),
                  const SizedBox(height: 20),
                  Text('Lot reserved for 7 days', style: KsnText.headlineMd),
                  const SizedBox(height: 8),
                  Text('Your ₱20,000 reservation fee is safely held in KSN Escrow while Silay Realty Group provides the certified TCT copy.', textAlign: TextAlign.center, style: KsnText.bodyMd.variant),
                  const SizedBox(height: 12),
                  const KsnPill('Ref #KSN-RES-9042'),
                  const SizedBox(height: 24),
                  KsnCard(
                    color: KsnColors.surfaceLow,
                    child: Column(children: [
                      LotSummary(lot: lot),
                      const SizedBox(height: 8),
                      Align(alignment: Alignment.centerLeft, child: Text('${agent.name} · ${agent.agency}', style: KsnText.labelMd.variant)),
                      const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: KsnDivider()),
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Amount held', style: KsnText.labelSm.variant),
                          Text('₱20,000 · GCash', style: KsnText.labelLg.tabular),
                        ]),
                        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text('Hold expires', style: KsnText.labelSm.variant),
                          Text('Dec 9, 2026', style: KsnText.labelLg),
                        ]),
                      ]),
                    ]),
                  ),
                ]),
              ),
            ),
            KsnButton(label: 'Track My Reservation', onPressed: () => context.go('/buyer/reservations')),
            const SizedBox(height: 8),
            KsnButton(label: 'Message ${agent.name.split(' ').first}', style: KsnButtonStyle.outlined, onPressed: () => context.go('/buyer/messages')),
          ]),
        ),
      ),
    );
  }
}
