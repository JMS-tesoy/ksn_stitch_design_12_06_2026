import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/auth_controller.dart';
import '../../auth/auth_service.dart';
import '../../data/mock_data.dart';
import '../../router/navigation.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_map.dart';
import '../../widgets/ksn_widgets.dart';

class _AgentLot {
  const _AgentLot(this.id, this.status, this.meta, this.price, this.place, this.note, this.actions, {this.hold = false});
  final String id, status, meta, price, place, note;
  final List<String> actions;
  final bool hold;
}

const _agentLots = [
  _AgentLot('silay-500', 'Live · Clean Title', '612 views · 3 leads', '₱2,800,000 · 500 sqm', 'Brgy. Guinhalaran, Silay City', 'Updated 2 days ago', ['Edit', 'Pause']),
  _AgentLot('bacolod-1200', 'Live · Corner Lot', '485 views · 2 leads', '₱5,400,000 · 1,200 sqm', 'Brgy. Mandalagan, Bacolod City', 'Updated 5 days ago', ['Edit', 'Mark Sold']),
  _AgentLot('valencia-750', 'Reserved · ₱20k Hold', 'Buyer: Juan Dela Cruz', '₱3,200,000 · 800 sqm', 'Brgy. Bong-ao, Valencia', '7-day reservation active', ['Message buyer', 'View lot'], hold: true),
  _AgentLot('bago-2400', 'TCT Review', 'Submitted today', '₱3,600,000 · 2,400 sqm', 'Brgy. Ma-ao, Bago City', 'Verifying Registry of Deeds copy', []),
];

Widget _lotCard(BuildContext context, _AgentLot l, {bool dashboard = false}) {
  final review = l.status.startsWith('TCT');
  final reserved = l.hold;
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: KsnCard(
      padding: const EdgeInsets.all(12),
      child: Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          KsnImage(lotById(l.id).cover, radius: KsnRadius.md, width: 84, height: 84),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              review ? KsnPill.sand(l.status) : reserved ? KsnPill.sand(l.status) : KsnPill(l.status),
              const SizedBox(height: 4),
              Text(l.meta, style: KsnText.labelSm.variant),
              Text(l.price, style: KsnText.titleMd.tabular),
              Text(l.place, style: KsnText.labelMd.variant, maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(l.note, style: KsnText.labelSm.variant),
            ]),
          ),
        ]),
        if (!review) ...[
          const SizedBox(height: 12),
          Row(children: [
            for (final a in (dashboard ? const ['Edit', 'Preview'] : l.actions)) ...[
              Expanded(
                child: KsnButton(
                  label: a,
                  style: KsnButtonStyle.outlined,
                  height: 40,
                  onPressed: () {
                    if (a == 'Preview' || a == 'View lot') {
                      context.push('/property/${l.id}');
                    } else if (a == 'Message buyer') {
                      context.push('/messages');
                    } else {
                      showKsnToast(context, '$a — ${l.place.split(',').first}');
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
            ],
            if (!reserved)
              Expanded(child: KsnButton(label: 'Boost', icon: Icons.rocket_launch_outlined, style: KsnButtonStyle.tonal, height: 40, onPressed: () => context.push('/agent/boost-listing?lot=${l.id}'))),
          ]),
        ],
      ]),
    ),
  );
}

// ───────────────────────── Dashboard ─────────────────────────

class AgentDashboardScreen extends ConsumerStatefulWidget {
  const AgentDashboardScreen({super.key});
  @override
  ConsumerState<AgentDashboardScreen> createState() => _AgentDashboardScreenState();
}

class _AgentDashboardScreenState extends ConsumerState<AgentDashboardScreen> {
  int _f = 0;

  @override
  Widget build(BuildContext context) {
    final shown = [for (final l in _agentLots.take(3)) if (_f == 0 || (_f == 1 && !l.status.startsWith('TCT')) || (_f == 2 && l.status.startsWith('TCT'))) l];
    Widget stat(String v, String l) => Expanded(
          child: KsnCard(
            padding: const EdgeInsets.symmetric(vertical: 14),
            color: KsnColors.surfaceLow,
            child: Column(children: [Text(v, style: KsnText.headlineMd.tabular.colored(KsnColors.primary)), Text(l, style: KsnText.labelSm.variant)]),
          ),
        );
    return SafeArea(
      bottom: false,
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, kDockInset + 24), children: [
        Row(children: [
          KsnAvatar(asset: Assets.clarisse, size: 48),
          const SizedBox(width: 12),
          Expanded(
            child: GestureDetector(
              onTap: () => context.push('/agent/profile'),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [Text('Clarisse Santos', style: KsnText.titleMd), const SizedBox(width: 4), const Icon(Icons.verified, size: 18, color: KsnColors.primary)]),
                Text('Silay Realty · PRC #0024819', style: KsnText.labelMd.variant),
              ]),
            ),
          ),
          SizedBox(width: 124, child: KsnButton(label: 'Post lot', icon: Icons.add, height: 40, onPressed: () => context.push('/agent/post-listing'))),
        ]),
        const SizedBox(height: 20),
        Row(children: [stat('6', 'Active lots'), const SizedBox(width: 8), stat('1,420', 'Lot views'), const SizedBox(width: 8), stat('5', 'New leads')]),
        const SizedBox(height: 12),
        KsnCard(
          onTap: () => context.push('/agent/billing'),
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            const Icon(Icons.account_balance_wallet_outlined, color: KsnColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Pro Agent Plan · GCash •••• 4821', style: KsnText.labelLg),
                Text('Billing, boost receipts & payouts', style: KsnText.labelSm.variant),
              ]),
            ),
            const Icon(Icons.chevron_right, color: KsnColors.onSurfaceVariant),
          ]),
        ),
        const SizedBox(height: 20),
        KsnCard(
          color: KsnColors.primaryContainer.withValues(alpha: .35),
          borderColor: KsnColors.primaryContainer,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.event_available_outlined, color: KsnColors.primary),
              const SizedBox(width: 8),
              Expanded(child: Text('Next buyer viewing', style: KsnText.titleMd)),
              const KsnPill('Confirmed'),
            ]),
            const SizedBox(height: 8),
            Text('Juan Dela Cruz · 500 sqm Silay Lot', style: KsnText.labelLg),
            Text('Wed, Dec 9 · 10:30 AM · Brgy. Guinhalaran Hall', style: KsnText.labelMd.variant),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: KsnButton(label: 'Message buyer', height: 40, onPressed: () => context.push('/messages'))),
              const SizedBox(width: 8),
              Expanded(child: KsnButton(label: 'View all leads', style: KsnButtonStyle.outlined, height: 40, onPressed: () => context.go('/agent/leads'))),
            ]),
          ]),
        ),
        const SizedBox(height: 24),
        KsnSectionHeader('My listings', action: 'Manage all', onAction: () => context.go('/agent/listings')),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: Wrap(spacing: 8, children: [
              for (final (i, t) in ['All (3)', 'Active (2)', 'Under review (1)'].indexed) KsnChip(t, compact: true, selected: _f == i, onTap: () => setState(() => _f = i)),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        for (final l in shown) _lotCard(context, l, dashboard: true),
        KsnButton(label: '+ Add new', style: KsnButtonStyle.outlined, onPressed: () => context.push('/agent/post-listing')),
      ]),
    );
  }
}

// ───────────────────────── Leads ─────────────────────────

class AgentLeadsScreen extends StatefulWidget {
  const AgentLeadsScreen({super.key});
  @override
  State<AgentLeadsScreen> createState() => _AgentLeadsScreenState();
}

class _AgentLeadsScreenState extends State<AgentLeadsScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    Widget lead(String initials, String name, String meta, String status, List<Widget> body, List<(String, VoidCallback, bool)> actions, {bool verified = false}) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: KsnCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                KsnAvatar(initials: initials, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [Flexible(child: Text(name, style: KsnText.titleMd)), if (verified) ...[const SizedBox(width: 4), const Icon(Icons.verified, size: 16, color: KsnColors.primary)]]),
                    Text(meta, style: KsnText.labelSm.variant),
                  ]),
                ),
                status == 'Confirmed' ? KsnPill(status) : KsnPill.sand(status),
              ]),
              const SizedBox(height: 12),
              ...body,
              const SizedBox(height: 12),
              Row(children: [
                for (final (i, a) in actions.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(child: KsnButton(label: a.$1, height: 40, style: a.$3 ? KsnButtonStyle.primary : KsnButtonStyle.outlined, onPressed: a.$2)),
                ],
              ]),
            ]),
          ),
        );

    final visits = [
      lead('JD', 'Juan Dela Cruz', 'Bank / Pag-IBIG · Bacolod', 'Confirmed', [
        Text('500 sqm Silay Lot · ₱2,800,000', style: KsnText.labelLg),
        Text('Site visit: Wed, Dec 9 · 10:30 AM', style: KsnText.labelMd.variant),
      ], [('Reply in chat', () => context.push('/messages'), true), ('View lot', () => context.push('/property/silay-500'), false)], verified: true),
      lead('MR', 'Maria Clara Reyes', 'Spot Cash · Iloilo / Negros', 'Requested', [
        Text('1,200 sqm Mandalagan · ₱5,400,000', style: KsnText.labelLg),
        Text('Requested: Sat, Dec 12 · 2:00 PM', style: KsnText.labelMd.variant),
      ], [('Confirm visit', () => showKsnToast(context, 'Visit confirmed for Maria Clara'), true), ('Message', () => context.push('/messages'), false)]),
    ];
    final inquiry = lead('CM', 'Carlo Mendoza', '2 hrs ago · New inquiry', 'New', [
      Text('"Is the 500 sqm Silay lot still available? Can we check the TCT copy?"', style: KsnText.bodyMd.variant),
    ], [('Reply to Carlo', () => context.push('/messages'), true)]);

    return SafeArea(
      bottom: false,
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, kDockInset + 24), children: [
        Row(children: [
          Expanded(child: Text('Buyer leads', style: KsnText.headlineMd)),
          const KsnPill('5 active'),
        ]),
        const SizedBox(height: 16),
        KsnTabBarLite(tabs: const ['All (3)', 'Site visits (2)', 'Inquiries (1)'], index: _tab, onChanged: (i) => setState(() => _tab = i)),
        const SizedBox(height: 16),
        if (_tab != 2) ...visits,
        if (_tab != 1) inquiry,
      ]),
    );
  }
}

// ───────────────────────── Manage listings ─────────────────────────

class ManageListingsScreen extends StatefulWidget {
  const ManageListingsScreen({super.key});
  @override
  State<ManageListingsScreen> createState() => _ManageListingsScreenState();
}

class _ManageListingsScreenState extends State<ManageListingsScreen> {
  int _f = 0;
  static const _filters = ['All (4)', 'Live (2)', 'Reserved (1)', 'Review (1)'];

  @override
  Widget build(BuildContext context) {
    bool match(_AgentLot l) => switch (_f) { 1 => l.status.startsWith('Live'), 2 => l.hold, 3 => l.status.startsWith('TCT'), _ => true };
    return SafeArea(
      bottom: false,
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, kDockInset + 24), children: [
        Row(children: [
          Expanded(child: Text('Manage listings', style: KsnText.headlineMd)),
          SizedBox(width: 110, child: KsnButton(label: 'Post lot', icon: Icons.add, height: 40, onPressed: () => context.push('/agent/post-listing'))),
        ]),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [for (final (i, t) in _filters.indexed) Padding(padding: const EdgeInsets.only(right: 8), child: KsnChip(t, selected: _f == i, onTap: () => setState(() => _f = i)))]),
        ),
        const SizedBox(height: 16),
        for (final l in _agentLots.where(match)) _lotCard(context, l),
      ]),
    );
  }
}

// ───────────────────────── Post listing ─────────────────────────

class PostListingDetailsScreen extends StatefulWidget {
  const PostListingDetailsScreen({super.key});
  @override
  State<PostListingDetailsScreen> createState() => _PostListingDetailsScreenState();
}

class _PostListingDetailsScreenState extends State<PostListingDetailsScreen> {
  int _class = 0, _prov = 0, _title = 0;
  final _terms = <int>{0, 1};
  final _area = TextEditingController(text: '500');
  final _price = TextEditingController(text: '2800000');

  @override
  void dispose() {
    _area.dispose();
    _price.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = double.tryParse(_area.text) ?? 0;
    final p = double.tryParse(_price.text.replaceAll(',', '')) ?? 0;
    final per = a > 0 ? (p / a).round() : 0;
    Widget group(String t, Widget c) => Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: KsnText.titleMd), const SizedBox(height: 8), c]),
        );
    Widget chips(List<String> items, bool Function(int) sel, void Function(int) tap) =>
        Wrap(spacing: 8, runSpacing: 8, children: [for (final (i, t) in items.indexed) KsnChip(t, selected: sel(i), onTap: () => setState(() => tap(i)))]);
    return KsnPage(
      title: 'Post a lot',
      subtitle: 'Step 1 of 2',
      onBack: () => ksnPop(context),
      bottom: KsnButton(label: 'Continue to photos & pin', trailingIcon: Icons.arrow_forward, onPressed: () => context.push('/agent/post-listing/media')),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        group('Land classification', chips(['Residential Lot', 'Agricultural', 'Commercial', 'Beachfront'], (i) => _class == i, (i) => _class = i)),
        group('Province', chips(['Negros Occidental', 'Negros Oriental'], (i) => _prov == i, (i) => _prov = i)),
        const KsnTextField(label: 'City / Town', initialValue: 'Silay City'),
        const SizedBox(height: 16),
        const KsnTextField(label: 'Barangay', initialValue: 'Guinhalaran'),
        const SizedBox(height: 16),
        const KsnTextField(label: 'Listing headline', initialValue: 'Clean-title residential lot near the highway'),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: KsnTextField(label: 'Lot area (sqm)', controller: _area, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}))),
          const SizedBox(width: 12),
          Expanded(child: KsnTextField(label: 'Total price (₱)', controller: _price, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}))),
        ]),
        const SizedBox(height: 12),
        KsnCard(
          color: KsnColors.surfaceLow,
          padding: const EdgeInsets.all(12),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('Computed price per sqm', style: KsnText.bodyMd.variant),
            Text('${php(per)} / sqm', style: KsnText.titleMd.tabular.colored(KsnColors.primary)),
          ]),
        ),
        const SizedBox(height: 20),
        group('Title & legal status', chips(['Clean Title (TCT)', 'OCT', 'Tax Dec Only', 'DAR Cleared'], (i) => _title == i, (i) => _title = i)),
        group('Accepted payment terms', chips(['Spot Cash', 'Bank Financing', 'Pag-IBIG', 'In-house Installment'], _terms.contains, (i) => _terms.contains(i) ? _terms.remove(i) : _terms.add(i))),
      ]),
    );
  }
}

class PostListingMediaScreen extends StatefulWidget {
  const PostListingMediaScreen({super.key});
  @override
  State<PostListingMediaScreen> createState() => _PostListingMediaScreenState();
}

class _PostListingMediaScreenState extends State<PostListingMediaScreen> {
  final _utils = <int>{0, 1, 2};
  bool _uploaded = false;

  @override
  Widget build(BuildContext context) {
    return KsnPage(
      title: 'Photos & pin',
      subtitle: 'Step 2 of 2',
      onBack: () => ksnPop(context),
      bottom: KsnButton(label: 'Publish lot listing', icon: Icons.check_circle_outline, onPressed: () => context.push('/agent/listing-published')),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('Lot photos (3 of 8)', style: KsnText.titleMd)),
          Text('Tap to set cover', style: KsnText.labelSm.variant),
        ]),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: [
            for (final (i, a) in [Assets.silay, Assets.aerial, Assets.valencia].indexed)
              ClipRRect(
                borderRadius: BorderRadius.circular(KsnRadius.md),
                child: Stack(fit: StackFit.expand, children: [
                  Image.asset(a, fit: BoxFit.cover),
                  if (i == 0) Positioned(left: 6, top: 6, child: KsnPill.sand('Cover')),
                ]),
              ),
            GestureDetector(
              onTap: () => showKsnToast(context, 'Photo picker opens here'),
              child: Container(
                decoration: BoxDecoration(color: KsnColors.surfaceLow, borderRadius: BorderRadius.circular(KsnRadius.md), border: Border.all(color: KsnColors.outline)),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Icons.add_a_photo_outlined, color: KsnColors.primary),
                  const SizedBox(height: 4),
                  Text('Add photo', style: KsnText.labelSm.variant),
                ]),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Text('Pin lot location', style: KsnText.titleMd),
        const SizedBox(height: 8),
        Container(
          height: 160,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(KsnRadius.lg), border: Border.all(color: KsnColors.outlineVariant)),
          clipBehavior: Clip.antiAlias,
          child: const KsnMapCanvas(singlePinId: 'silay-500'),
        ),
        const SizedBox(height: 8),
        Row(children: [
          const Icon(Icons.location_on, size: 18, color: KsnColors.primary),
          const SizedBox(width: 4),
          Expanded(child: Text('Pinned: 10.7950° N, 122.9760° E · Brgy. Guinhalaran, Silay City', style: KsnText.labelMd.variant)),
        ]),
        const SizedBox(height: 24),
        Text('Available utilities & access', style: KsnText.titleMd),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (i, t) in ['Paved Road', 'Electricity', 'Water Line', 'Fiber Internet'].indexed)
            KsnChip(t, selected: _utils.contains(i), onTap: () => setState(() => _utils.contains(i) ? _utils.remove(i) : _utils.add(i))),
        ]),
        const SizedBox(height: 24),
        KsnCard(
          color: KsnColors.surfaceLow,
          child: Row(children: [
            const Icon(Icons.description_outlined, color: KsnColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('TCT / Tax Dec copy', style: KsnText.titleMd.copyWith(fontSize: 15)),
                Text(_uploaded ? 'tct_copy.pdf attached' : 'Required for Verified badge', style: KsnText.labelSm.variant),
              ]),
            ),
            SizedBox(width: 110, child: KsnButton(label: _uploaded ? 'Replace' : 'Upload PDF', style: KsnButtonStyle.outlined, height: 40, onPressed: () => setState(() => _uploaded = true))),
          ]),
        ),
      ]),
    );
  }
}

class ListingPublishedScreen extends StatelessWidget {
  const ListingPublishedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 64, height: 64, decoration: const BoxDecoration(color: KsnColors.primaryContainer, shape: BoxShape.circle), child: const Icon(Icons.check_circle, size: 36, color: KsnColors.primary)),
        const SizedBox(height: 16),
        Text('Listing submitted for review', textAlign: TextAlign.center, style: KsnText.headlineSm),
        const SizedBox(height: 8),
        Text('We are verifying your TCT copy. Your lot will go live to Negros buyers shortly.', textAlign: TextAlign.center, style: KsnText.bodyMd.variant),
        const SizedBox(height: 16),
        KsnCard(
          color: KsnColors.surfaceLow,
          padding: const EdgeInsets.all(10),
          child: Row(children: [
            KsnImage(Assets.silay, radius: KsnRadius.md, width: 56, height: 56),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('₱2,800,000 · 500 sqm', style: KsnText.titleMd.tabular),
                Text('Brgy. Guinhalaran, Silay City', style: KsnText.labelMd.variant),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        KsnButton(label: 'Boost Listing', icon: Icons.rocket_launch_outlined, onPressed: () => context.push('/agent/boost-listing?lot=silay-500')),
        const SizedBox(height: 8),
        KsnButton(label: 'Preview Lot', style: KsnButtonStyle.outlined, onPressed: () => context.push('/property/silay-500')),
        TextButton(onPressed: () => context.go('/agent/dashboard'), child: Text('Back to Agent Dashboard', style: KsnText.labelLg.variant)),
      ]),
    );
  }
}

// ───────────────────────── Boost ─────────────────────────

class BoostListingScreen extends StatefulWidget {
  const BoostListingScreen({super.key, this.lotId = 'silay-500'});
  final String lotId;
  @override
  State<BoostListingScreen> createState() => _BoostListingScreenState();
}

class _BoostListingScreenState extends State<BoostListingScreen> {
  int _plan = 1, _pay = 0;
  bool _done = false;
  static const _plans = [
    ('7-Day Spotlight', 'Top of Silay search · ~1,500 views', 299, null),
    ('14-Day Featured', 'Home carousel + Map pin · ~3,200 views', 549, 'Popular'),
    ('30-Day Negros Wide', 'All Negros feeds + push alert · ~6,500 views', 990, null),
  ];

  @override
  Widget build(BuildContext context) {
    final lot = lotById(widget.lotId);
    final plan = _plans[_plan];
    return KsnPage(
      title: 'Boost listing',
      onBack: () => ksnPop(context),
      bottom: _done
          ? KsnButton(label: 'Back to Dashboard', onPressed: () => context.go('/agent/dashboard'))
          : KsnButton(label: 'Promote lot for ${php(plan.$3)}', icon: Icons.rocket_launch_outlined, onPressed: () => setState(() => _done = true)),
      child: _done
          ? Padding(
              padding: const EdgeInsets.only(top: 48),
              child: Column(children: [
                Container(width: 72, height: 72, decoration: const BoxDecoration(color: KsnColors.primaryContainer, shape: BoxShape.circle), child: const Icon(Icons.rocket_launch, size: 36, color: KsnColors.primary)),
                const SizedBox(height: 16),
                Text('Lot is now Featured!', style: KsnText.headlineMd),
                const SizedBox(height: 8),
                Text('Your Silay 500 sqm lot is now pinned to Featured Negros listings.', textAlign: TextAlign.center, style: KsnText.bodyMd.variant),
              ]),
            )
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              KsnCard(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  KsnImage(lot.cover, radius: KsnRadius.md, width: 64, height: 64),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Boosting lot', style: KsnText.labelSm.variant),
                      Text('${php(lot.pricePhp)} · ${sqm(lot.areaSqm)}', style: KsnText.titleMd.tabular),
                      Text(lot.locationLine, style: KsnText.labelMd.variant),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 20),
              Text('Choose featured duration', style: KsnText.titleMd),
              const SizedBox(height: 8),
              for (final (i, p) in _plans.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GestureDetector(
                    onTap: () => setState(() => _plan = i),
                    child: AnimatedContainer(
                      duration: KsnMotion.state,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: _plan == i ? KsnColors.primaryContainer.withValues(alpha: .35) : KsnColors.surface,
                        borderRadius: BorderRadius.circular(KsnRadius.md),
                        border: Border.all(color: _plan == i ? KsnColors.primary : KsnColors.outlineVariant, width: _plan == i ? 2 : 1),
                      ),
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [Text(p.$1, style: KsnText.titleMd.copyWith(fontSize: 15)), if (p.$4 != null) ...[const SizedBox(width: 8), KsnPill.sand(p.$4!)]]),
                            Text(p.$2, style: KsnText.labelSm.variant),
                          ]),
                        ),
                        Text(php(p.$3), style: KsnText.titleMd.tabular.colored(KsnColors.primary)),
                      ]),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              KsnCard(
                color: KsnColors.surfaceLow,
                child: Row(children: [
                  const Icon(Icons.trending_up, color: KsnColors.primary),
                  const SizedBox(width: 12),
                  Expanded(child: Text('Estimated reach', style: KsnText.bodyMd.variant)),
                  Text(['2.5x views (~1,500 buyers)', '4x views (~3,200 buyers)', '8x views (~6,500 buyers)'][_plan], style: KsnText.labelLg),
                ]),
              ),
              const SizedBox(height: 20),
              Text('Payment method', style: KsnText.titleMd),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [for (final (i, t) in ['GCash', 'Maya', 'Card'].indexed) KsnChip(t, selected: _pay == i, onTap: () => setState(() => _pay = i))]),
            ]),
    );
  }
}

// ───────────────────────── Billing ─────────────────────────

class AgentBillingScreen extends StatefulWidget {
  const AgentBillingScreen({super.key});
  @override
  State<AgentBillingScreen> createState() => _AgentBillingScreenState();
}

class _AgentBillingScreenState extends State<AgentBillingScreen> {
  bool _pro = true;

  @override
  Widget build(BuildContext context) {
    Widget receipt(String t, String s, String amt) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: KsnText.labelLg), Text(s, style: KsnText.labelSm.variant)])),
            Text(amt, style: KsnText.labelLg.tabular),
          ]),
        );
    return KsnPage(
      title: 'Billing & plan',
      onBack: () => ksnPop(context),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        KsnCard(
          color: KsnColors.primary,
          borderColor: KsnColors.primary,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.workspace_premium, color: Colors.white),
              const SizedBox(width: 8),
              Expanded(child: Text(_pro ? 'Kogihan Pro Agent' : 'Kogihan Free', style: KsnText.titleMd.onPrimary)),
              KsnPill(_pro ? 'Active' : 'Free'),
            ]),
            const SizedBox(height: 8),
            Text(_pro ? '₱499 / mo' : '₱0 / mo', style: KsnText.headlineLg.tabular.onPrimary),
            Text(_pro ? 'Renews Dec 24, 2026' : 'Upgrade anytime', style: KsnText.labelMd.colored(Colors.white70)),
            const SizedBox(height: 12),
            for (final b in ['Unlimited active lot listings (6/∞ used)', '20% off Featured listing boosts', 'Priority PRC Verified badge in search'])
              Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Text('• $b', style: KsnText.bodyMd.colored(Colors.white))),
          ]),
        ),
        const SizedBox(height: 12),
        KsnTabBarLite(tabs: const ['Free · ₱0', 'Pro · ₱499/mo'], index: _pro ? 1 : 0, onChanged: (i) => setState(() => _pro = i == 1)),
        const SizedBox(height: 24),
        Text('Linked payout & billing', style: KsnText.headlineSm),
        const SizedBox(height: 8),
        KsnCard(
          child: Row(children: [
            const Icon(Icons.account_balance_wallet_outlined, color: KsnColors.primary),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('GCash · •••• 4821', style: KsnText.labelLg), Text('Clarisse Santos · Instant payout', style: KsnText.labelSm.variant)])),
          ]),
        ),
        const SizedBox(height: 24),
        Row(children: [Expanded(child: Text('Recent receipts', style: KsnText.headlineSm)), Text('Last 30 days', style: KsnText.labelMd.variant)]),
        receipt('14-Day Featured · Silay Lot', 'Dec 1 · Paid via GCash', '-₱549'),
        const KsnDivider(),
        receipt('Pro Agent Monthly Plan', 'Nov 24 · Paid via GCash', '-₱499'),
        const KsnDivider(),
        receipt('7-Day Spotlight · Bacolod Lot', 'Nov 12 · Paid via Maya', '-₱299'),
        const SizedBox(height: 16),
        KsnButton(label: 'Boost a listing', icon: Icons.rocket_launch_outlined, onPressed: () => context.push('/agent/boost-listing?lot=silay-500')),
      ]),
    );
  }
}

// ───────────────────────── Agent profile ─────────────────────────

class AgentProfileScreen extends ConsumerStatefulWidget {
  const AgentProfileScreen({super.key});
  @override
  ConsumerState<AgentProfileScreen> createState() => _AgentProfileScreenState();
}

class _AgentProfileScreenState extends ConsumerState<AgentProfileScreen> {
  int _state = 0;
  bool _sms = true;

  @override
  Widget build(BuildContext context) {
    final verified = _state == 0;
    Widget kv(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(k, style: KsnText.bodyMd.variant), Text(v, style: KsnText.labelLg.tabular)]),
        );
    return KsnPage(
      title: 'Agent profile',
      subtitle: 'Preview seller badge state',
      onBack: () => ksnPop(context),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          KsnButton(
            label: 'Account security',
            style: KsnButtonStyle.outlined,
            icon: Icons.shield_outlined,
            onPressed: () => context.push('/profile/security'),
          ),
          const SizedBox(height: 8),
          KsnButton(
            label: 'Sign out',
            style: KsnButtonStyle.outlined,
            icon: Icons.logout,
            onPressed: () async {
              final router = GoRouter.of(context);
              try {
                await ref.read(authProvider.notifier).signOut();
              } catch (error) {
                if (context.mounted) {
                  showKsnToast(context, authFailureMessage(error));
                }
                return;
              }
              if (context.mounted) showKsnToast(context, 'Signed out.');
              router.go('/buyer/home');
            },
          ),
        ],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, children: [for (final (i, t) in ['PRC Verified', 'Direct Owner', 'Unverified'].indexed) KsnChip(t, selected: _state == i, onTap: () => setState(() => _state = i))]),
        const SizedBox(height: 20),
        Center(
          child: Column(children: [
            KsnAvatar(asset: Assets.clarisse, size: 88),
            const SizedBox(height: 12),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Text('Clarisse Santos', style: KsnText.headlineMd),
              if (verified) ...[const SizedBox(width: 6), const Icon(Icons.verified, color: KsnColors.primary)],
            ]),
            Text(['Licensed Real Estate Broker · Silay Realty', 'Direct Owner · Independent Seller', 'Seller · Verification pending'][_state], style: KsnText.bodyMd.variant),
            const SizedBox(height: 4),
            Text('4.9 ★ (28 buyer reviews)', style: KsnText.labelMd.colored(KsnColors.secondary)),
          ]),
        ),
        const SizedBox(height: 24),
        Text('Accreditation & trust', style: KsnText.headlineSm),
        const SizedBox(height: 8),
        KsnCard(
          color: KsnColors.surfaceLow,
          child: Column(children: [
            Row(children: [
              Icon(verified ? Icons.verified : Icons.info_outline, color: verified ? KsnColors.primary : KsnColors.onSurfaceVariant),
              const SizedBox(width: 8),
              Expanded(child: Text(['PRC Verified', 'Direct Owner', 'Unverified'][_state], style: KsnText.titleMd)),
            ]),
            const SizedBox(height: 8),
            if (verified) ...[kv('PRC License No.', '0024819'), kv('DHSUD Reg. No.', 'R6-B-0412'), kv('Valid until', 'Dec 2027')]
            else
              Text(_state == 1 ? 'Owner identity checked. Upload a TCT per listing to earn the Verified badge.' : 'Upload your PRC license or valid ID to get a verified badge.', style: KsnText.bodyMd.variant),
          ]),
        ),
        const SizedBox(height: 24),
        Text('Brokerage details', style: KsnText.headlineSm),
        const SizedBox(height: 8),
        const KsnTextField(label: 'Agency / Brokerage name', initialValue: 'Silay Realty Group'),
        const SizedBox(height: 16),
        const KsnTextField(label: 'Coverage areas', initialValue: 'Silay, Talisay, Bacolod, Bago'),
        const SizedBox(height: 16),
        const KsnTextField(label: 'Office phone / Viber', initialValue: '+63 34 495 1204', keyboardType: TextInputType.phone),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _sms,
          onChanged: (v) => setState(() => _sms = v),
          title: Text('Instant lead SMS alerts', style: KsnText.titleMd.copyWith(fontSize: 15)),
          subtitle: Text('Notify on new buyer inquiries & bookings', style: KsnText.labelSm.variant),
        ),
      ]),
    );
  }
}
