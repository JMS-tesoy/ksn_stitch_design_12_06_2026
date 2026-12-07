import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/mock_data.dart';
import '../../models/models.dart';
import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_map.dart';
import '../../widgets/ksn_widgets.dart';

class _AgentLot {
  const _AgentLot(
    this.id,
    this.status,
    this.meta,
    this.pricePhp,
    this.areaSqm,
    this.barangay,
    this.municipality,
    this.note,
    this.actions, {
    this.hold = false,
  });
  final String id, status, meta, barangay, municipality, note;
  final int pricePhp, areaSqm;
  final List<String> actions;
  final bool hold;

  String get price => '${php(pricePhp)} · ${sqm(areaSqm)}';
  String get place => 'Brgy. $barangay, $municipality';
}

const _agentLots = [
  _AgentLot(
    'silay-500',
    'Live · Clean Title',
    '612 views · 3 leads',
    2800000,
    500,
    'Guinhalaran',
    'Silay City',
    'Updated 2 days ago',
    ['Edit', 'Pause'],
  ),
  _AgentLot(
    'bacolod-1200',
    'Live · Corner Lot',
    '485 views · 2 leads',
    5400000,
    1200,
    'Mandalagan',
    'Bacolod City',
    'Updated 5 days ago',
    ['Edit', 'Mark Sold'],
  ),
  _AgentLot(
    'valencia-750',
    'Reserved · ₱20k Hold',
    'Buyer: Juan Dela Cruz',
    3200000,
    800,
    'Bong-ao',
    'Valencia',
    '7-day reservation active',
    ['Message buyer', 'View lot'],
    hold: true,
  ),
  _AgentLot(
    'bago-2400',
    'TCT Review',
    'Submitted today',
    3600000,
    2400,
    'Ma-ao',
    'Bago City',
    'Verifying Registry of Deeds copy',
    [],
  ),
];

Widget _lotCard(BuildContext context, _AgentLot l, {bool dashboard = false}) {
  final review = l.status.startsWith('TCT');
  final reserved = l.hold;
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: KsnCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              KsnImage(
                lotById(l.id).cover,
                radius: KsnRadius.md,
                width: 84,
                height: 84,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    review
                        ? KsnPill.sand(l.status)
                        : reserved
                        ? KsnPill.sand(l.status)
                        : KsnPill(l.status),
                    const SizedBox(height: 4),
                    Text(l.meta, style: KsnText.labelSm.variant),
                    Text(l.price, style: KsnText.titleMd.tabular),
                    Text(
                      l.place,
                      style: KsnText.labelMd.variant,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(l.note, style: KsnText.labelSm.variant),
                  ],
                ),
              ),
            ],
          ),
          if (!review) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                for (final a
                    in (dashboard ? const ['Edit', 'Preview'] : l.actions)) ...[
                  Expanded(
                    child: KsnButton(
                      label: a,
                      style: KsnButtonStyle.outlined,
                      height: 40,
                      onPressed: () {
                        if (a == 'Edit') {
                          context.push('/agent/listings/${l.id}/edit');
                        } else if (a == 'Preview' || a == 'View lot') {
                          context.push('/property/${l.id}');
                        } else if (a == 'Message buyer') {
                          context.go('/agent/messages');
                        } else {
                          showKsnToast(
                            context,
                            '$a — ${l.place.split(',').first}',
                          );
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                if (!reserved)
                  Expanded(
                    child: KsnButton(
                      label: 'Boost',
                      icon: Icons.rocket_launch_outlined,
                      style: KsnButtonStyle.tonal,
                      height: 40,
                      onPressed: () =>
                          context.push('/agent/boost-listing?lot=${l.id}'),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    ),
  );
}

// ───────────────────────── Dashboard ─────────────────────────

class AgentDashboardScreen extends ConsumerStatefulWidget {
  const AgentDashboardScreen({super.key});
  @override
  ConsumerState<AgentDashboardScreen> createState() =>
      _AgentDashboardScreenState();
}

class _AgentDashboardScreenState extends ConsumerState<AgentDashboardScreen> {
  int _f = 0;

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final l in _agentLots.take(3))
        if (_f == 0 ||
            (_f == 1 && !l.status.startsWith('TCT')) ||
            (_f == 2 && l.status.startsWith('TCT')))
          l,
    ];
    Widget stat(String v, String l) => Expanded(
      child: KsnCard(
        padding: const EdgeInsets.symmetric(vertical: 14),
        color: KsnColors.surfaceLow,
        child: Column(
          children: [
            Text(
              v,
              style: KsnText.headlineMd.tabular.colored(KsnColors.primary),
            ),
            Text(l, style: KsnText.labelSm.variant),
          ],
        ),
      ),
    );
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, kDockInset + 24),
        children: [
          Row(
            children: [
              KsnAvatar(asset: Assets.clarisse, size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  onTap: () => context.push('/agent/profile'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text('Clarisse Santos', style: KsnText.titleMd),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.verified,
                            size: 18,
                            color: KsnColors.primary,
                          ),
                        ],
                      ),
                      Text(
                        'Silay Realty · PRC #0024819',
                        style: KsnText.labelMd.variant,
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: 124,
                child: KsnButton(
                  label: 'Post lot',
                  icon: Icons.add,
                  height: 40,
                  onPressed: () => context.push('/agent/post-listing'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              stat('6', 'Active lots'),
              const SizedBox(width: 8),
              stat('1,420', 'Lot views'),
              const SizedBox(width: 8),
              stat('5', 'New leads'),
            ],
          ),
          const SizedBox(height: 12),
          KsnCard(
            onTap: () => context.push('/agent/billing'),
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                const Icon(
                  Icons.account_balance_wallet_outlined,
                  color: KsnColors.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pro Agent Plan · GCash •••• 4821',
                        style: KsnText.labelLg,
                      ),
                      Text(
                        'Billing, boost receipts & payouts',
                        style: KsnText.labelSm.variant,
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right,
                  color: KsnColors.onSurfaceVariant,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          KsnCard(
            color: KsnColors.primaryContainer.withValues(alpha: .35),
            borderColor: KsnColors.primaryContainer,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.event_available_outlined,
                      color: KsnColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('Next buyer viewing', style: KsnText.titleMd),
                    ),
                    const KsnPill('Confirmed'),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Juan Dela Cruz · 500 sqm Silay Lot',
                  style: KsnText.labelLg,
                ),
                Text(
                  'Wed, Dec 9 · 10:30 AM · Brgy. Guinhalaran Hall',
                  style: KsnText.labelMd.variant,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: KsnButton(
                        label: 'Message buyer',
                        height: 40,
                        onPressed: () => context.go('/agent/messages'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: KsnButton(
                        label: 'View all leads',
                        style: KsnButtonStyle.outlined,
                        height: 40,
                        onPressed: () => context.go('/agent/leads'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          KsnSectionHeader(
            'My listings',
            action: 'Manage all',
            onAction: () => context.go('/agent/listings'),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (final (i, t) in [
                      'All (3)',
                      'Active (2)',
                      'Under review (1)',
                    ].indexed)
                      KsnChip(
                        t,
                        compact: true,
                        selected: _f == i,
                        onTap: () => setState(() => _f = i),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final l in shown) _lotCard(context, l, dashboard: true),
          KsnButton(
            label: '+ Add new',
            style: KsnButtonStyle.outlined,
            onPressed: () => context.push('/agent/post-listing'),
          ),
        ],
      ),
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
    Widget lead(
      String initials,
      String name,
      String meta,
      String status,
      List<Widget> body,
      List<(String, VoidCallback, bool)> actions, {
      bool verified = false,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: KsnCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                KsnAvatar(initials: initials, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(child: Text(name, style: KsnText.titleMd)),
                          if (verified) ...[
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.verified,
                              size: 16,
                              color: KsnColors.primary,
                            ),
                          ],
                        ],
                      ),
                      Text(meta, style: KsnText.labelSm.variant),
                    ],
                  ),
                ),
                status == 'Confirmed' ? KsnPill(status) : KsnPill.sand(status),
              ],
            ),
            const SizedBox(height: 12),
            ...body,
            const SizedBox(height: 12),
            Row(
              children: [
                for (final (i, a) in actions.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: KsnButton(
                      label: a.$1,
                      height: 40,
                      style: a.$3
                          ? KsnButtonStyle.primary
                          : KsnButtonStyle.outlined,
                      onPressed: a.$2,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );

    final visits = [
      lead(
        'JD',
        'Juan Dela Cruz',
        'Bank / Pag-IBIG · Bacolod',
        'Confirmed',
        [
          Text('500 sqm Silay Lot · ₱2,800,000', style: KsnText.labelLg),
          Text(
            'Site visit: Wed, Dec 9 · 10:30 AM',
            style: KsnText.labelMd.variant,
          ),
        ],
        [
          ('Reply in chat', () => context.go('/agent/messages'), true),
          ('View lot', () => context.push('/property/silay-500'), false),
        ],
        verified: true,
      ),
      lead(
        'MR',
        'Maria Clara Reyes',
        'Spot Cash · Iloilo / Negros',
        'Requested',
        [
          Text('1,200 sqm Mandalagan · ₱5,400,000', style: KsnText.labelLg),
          Text(
            'Requested: Sat, Dec 12 · 2:00 PM',
            style: KsnText.labelMd.variant,
          ),
        ],
        [
          (
            'Confirm visit',
            () => showKsnToast(context, 'Visit confirmed for Maria Clara'),
            true,
          ),
          ('Message', () => context.go('/agent/messages'), false),
        ],
      ),
    ];
    final inquiry = lead(
      'CM',
      'Carlo Mendoza',
      '2 hrs ago · New inquiry',
      'New',
      [
        Text(
          '"Is the 500 sqm Silay lot still available? Can we check the TCT copy?"',
          style: KsnText.bodyMd.variant,
        ),
      ],
      [('Reply to Carlo', () => context.go('/agent/messages'), true)],
    );

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, kDockInset + 24),
        children: [
          Row(
            children: [
              Expanded(child: Text('Buyer leads', style: KsnText.headlineMd)),
              const KsnPill('5 active'),
            ],
          ),
          const SizedBox(height: 16),
          KsnTabBarLite(
            tabs: const ['All (3)', 'Site visits (2)', 'Inquiries (1)'],
            index: _tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
          const SizedBox(height: 16),
          if (_tab != 2) ...visits,
          if (_tab != 1) inquiry,
        ],
      ),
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
    bool match(_AgentLot l) => switch (_f) {
      1 => l.status.startsWith('Live'),
      2 => l.hold,
      3 => l.status.startsWith('TCT'),
      _ => true,
    };
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, kDockInset + 24),
        children: [
          Row(
            children: [
              KsnIconButton(
                Icons.arrow_back,
                onTap: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go('/agent/dashboard');
                  }
                },
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Manage listings', style: KsnText.headlineMd),
              ),
              SizedBox(
                width: 124,
                child: KsnButton(
                  label: 'Post lot',
                  icon: Icons.add,
                  height: 40,
                  onPressed: () => context.push('/agent/post-listing'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (i, t) in _filters.indexed)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: KsnChip(
                      t,
                      selected: _f == i,
                      onTap: () => setState(() => _f = i),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          for (final l in _agentLots.where(match)) _lotCard(context, l),
        ],
      ),
    );
  }
}

// ───────────────────────── Post listing ─────────────────────────

class PostListingDetailsScreen extends StatelessWidget {
  const PostListingDetailsScreen({super.key});
  @override
  Widget build(BuildContext context) => const _ListingDetailsForm();
}

void _leaveListingEdit(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go('/agent/listings');
  }
}

class EditListingScreen extends StatelessWidget {
  const EditListingScreen({super.key, required this.lotId});
  final String lotId;

  @override
  Widget build(BuildContext context) {
    for (final listing in _agentLots) {
      if (listing.id == lotId) {
        return _ListingDetailsForm(key: ValueKey(listing.id), listing: listing);
      }
    }
    return KsnPage(
      title: 'Edit listing',
      onBack: () => _leaveListingEdit(context),
      child: const Text('Listing not found. Return to your listings.'),
    );
  }
}

class _ListingDetailsForm extends StatefulWidget {
  const _ListingDetailsForm({super.key, this.listing});
  final _AgentLot? listing;

  @override
  State<_ListingDetailsForm> createState() => _ListingDetailsFormState();
}

class _ListingDetailsFormState extends State<_ListingDetailsForm> {
  late int _class, _prov, _title;
  late final Set<int> _terms;
  late final TextEditingController _area, _price, _city, _barangay, _headline;

  @override
  void initState() {
    super.initState();
    final listing = widget.listing;
    LotListing? details;
    if (listing != null) {
      for (final lot in lots) {
        if (lot.id == listing.id &&
            lot.pricePhp == listing.pricePhp &&
            lot.areaSqm == listing.areaSqm &&
            lot.locationLine == listing.place) {
          details = lot;
          break;
        }
      }
    }
    _class = listing == null
        ? 0
        : switch (details?.zoning) {
            Zoning.residential => 0,
            Zoning.agricultural => 1,
            Zoning.commercial => 2,
            Zoning.coastal => 3,
            null => -1,
          };
    _prov = listing == null
        ? 0
        : switch (details?.province) {
            'Negros Occidental' => 0,
            'Negros Oriental' => 1,
            _ => -1,
          };
    if (listing == null) {
      _title = 0;
    } else if (details == null) {
      _title = -1;
    } else if (details.titleStatus == TitleStatus.taxDec) {
      _title = 2;
    } else if (details.titleLabel.contains('OCT')) {
      _title = 1;
    } else if (details.titleLabel.contains('TCT')) {
      _title = 0;
    } else {
      _title = -1;
    }
    _terms = listing == null ? {0, 1} : {};
    _area = TextEditingController(text: '${listing?.areaSqm ?? 500}');
    _price = TextEditingController(text: '${listing?.pricePhp ?? 2800000}');
    _city = TextEditingController(text: listing?.municipality ?? 'Silay City');
    _barangay = TextEditingController(
      text: listing == null ? 'Brgy. Guinhalaran' : 'Brgy. ${listing.barangay}',
    );
    _headline = TextEditingController(
      text: listing == null
          ? '500 sqm Flat Residential Lot near Silay Airport'
          : details?.title ?? '',
    );
  }

  @override
  void dispose() {
    _area.dispose();
    _price.dispose();
    _city.dispose();
    _barangay.dispose();
    _headline.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.listing != null;
    final a = double.tryParse(_area.text) ?? 0;
    final p = double.tryParse(_price.text.replaceAll(',', '')) ?? 0;
    final per = a > 0 ? (p / a).round() : 0;
    Widget group(String title, Widget child) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: KsnText.bodyMd),
        const SizedBox(height: 8),
        child,
      ],
    );
    Widget chips(
      List<String> items,
      bool Function(int) selected,
      void Function(int) onTap, {
      bool sand = false,
    }) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (i, label) in items.indexed)
          _PostListingOption(
            label: label,
            selected: selected(i),
            sand: sand,
            onTap: () => setState(() => onTap(i)),
          ),
      ],
    );
    final theme = Theme.of(context);
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(KsnRadius.md),
      borderSide: const BorderSide(color: KsnColors.outlineVariant),
    );
    return Scaffold(
      backgroundColor: KsnColors.surface,
      body: SafeArea(
        child: Column(
          children: [
            _PostListingHeader(
              title: editing ? 'Edit listing' : 'Post a lot',
              step: editing ? null : 1,
              onBack: editing ? () => _leaveListingEdit(context) : null,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 48),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Theme(
                      data: theme.copyWith(
                        inputDecorationTheme: theme.inputDecorationTheme
                            .copyWith(
                              fillColor: KsnColors.surfaceLow,
                              border: fieldBorder,
                              enabledBorder: fieldBorder,
                            ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (editing)
                            Text(
                              'Preview only. Changes are not saved.',
                              style: KsnText.labelMd.variant,
                            )
                          else
                            const _PostListingProgress(step: 1),
                          const SizedBox(height: 20),
                          group(
                            'Land classification',
                            chips(
                              [
                                'Residential Lot',
                                'Agricultural',
                                'Commercial',
                                'Beachfront',
                              ],
                              (i) => _class == i,
                              (i) => _class = i,
                            ),
                          ),
                          const SizedBox(height: 20),
                          group(
                            'Province',
                            _PostListingPair(
                              first: _PostListingOption(
                                label: 'Negros Occidental',
                                selected: _prov == 0,
                                rectangular: true,
                                onTap: () => setState(() => _prov = 0),
                              ),
                              second: _PostListingOption(
                                label: 'Negros Oriental',
                                selected: _prov == 1,
                                rectangular: true,
                                onTap: () => setState(() => _prov = 1),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          _PostListingPair(
                            first: KsnTextField(
                              label: 'City / Town',
                              controller: _city,
                            ),
                            second: KsnTextField(
                              label: 'Barangay',
                              controller: _barangay,
                            ),
                          ),
                          const SizedBox(height: 16),
                          KsnTextField(
                            label: 'Listing headline',
                            controller: _headline,
                          ),
                          const SizedBox(height: 16),
                          _PostListingPair(
                            first: KsnTextField(
                              label: 'Lot area (sqm)',
                              controller: _area,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setState(() {}),
                            ),
                            second: KsnTextField(
                              label: 'Total price (₱)',
                              controller: _price,
                              keyboardType: TextInputType.number,
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(height: 16),
                          KsnCard(
                            color: KsnColors.secondaryContainer.withValues(
                              alpha: .35,
                            ),
                            borderColor: KsnColors.warmSand,
                            radius: KsnRadius.md,
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Computed price per sqm',
                                    style: KsnText.bodyMd.variant,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    '${php(per)} / sqm',
                                    style: KsnText.titleMd.tabular.colored(
                                      KsnColors.primary,
                                    ),
                                    textAlign: TextAlign.end,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                          group(
                            'Title & legal status',
                            chips(
                              [
                                'Clean Title (TCT)',
                                'OCT',
                                'Tax Dec Only',
                                'DAR Cleared',
                              ],
                              (i) => _title == i,
                              (i) => _title = i,
                              sand: true,
                            ),
                          ),
                          const SizedBox(height: 20),
                          group(
                            'Accepted payment terms',
                            chips(
                              [
                                'Spot Cash',
                                'Bank Financing',
                                'Pag-IBIG',
                                'In-house Installment',
                              ],
                              _terms.contains,
                              (i) => _terms.contains(i)
                                  ? _terms.remove(i)
                                  : _terms.add(i),
                              sand: true,
                            ),
                          ),
                          const SizedBox(height: 24),
                          KsnButton(
                            label: editing
                                ? 'Save changes'
                                : 'Continue to photos & pin',
                            onPressed: editing
                                ? () => showKsnToast(
                                    context,
                                    'Preview only. Changes are not saved.',
                                  )
                                : () =>
                                      context.push('/agent/post-listing/media'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PostListingHeader extends StatelessWidget {
  const _PostListingHeader({required this.title, this.step, this.onBack});

  final String title;
  final int? step;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: KsnColors.outlineVariant)),
    ),
    child: Row(
      children: [
        Semantics(
          label: 'Back',
          button: true,
          child: Material(
            color: KsnColors.surfaceLow,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onBack ?? () => context.pop(),
              child: const SizedBox(
                width: 40,
                height: 40,
                child: Icon(Icons.arrow_back, size: 20),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            style: KsnText.headlineSm,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (step != null)
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: step == 1
                    ? KsnColors.secondaryContainer
                    : KsnColors.primaryContainer,
                borderRadius: BorderRadius.circular(KsnRadius.full),
              ),
              child: Text(
                'Step $step of 2',
                style: KsnText.labelMd,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
      ],
    ),
  );
}

class _PostListingProgress extends StatelessWidget {
  const _PostListingProgress({required this.step});

  final int step;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 1; i <= 2; i++) ...[
        if (i > 1) const SizedBox(width: 4),
        Expanded(
          child: Container(
            height: 6,
            decoration: BoxDecoration(
              color: i <= step ? KsnColors.primary : KsnColors.outlineVariant,
              borderRadius: BorderRadius.circular(KsnRadius.full),
            ),
          ),
        ),
      ],
    ],
  );
}

class _PostListingPair extends StatelessWidget {
  const _PostListingPair({required this.first, required this.second});

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final stacked =
          constraints.maxWidth < 280 ||
          MediaQuery.textScalerOf(context).scale(1) > 1.3;
      final width = stacked
          ? constraints.maxWidth
          : (constraints.maxWidth - 12) / 2;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          SizedBox(width: width, child: first),
          SizedBox(width: width, child: second),
        ],
      );
    },
  );
}

class _PostListingOption extends StatelessWidget {
  const _PostListingOption({
    required this.label,
    required this.selected,
    required this.onTap,
    this.sand = false,
    this.rectangular = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool sand;
  final bool rectangular;

  @override
  Widget build(BuildContext context) {
    final background = selected
        ? (sand ? KsnColors.secondaryContainer : KsnColors.primary)
        : KsnColors.surfaceLow;
    final foreground = selected && !sand
        ? KsnColors.onPrimary
        : KsnColors.onSurface;
    final border = selected
        ? (sand ? KsnColors.warmSand : KsnColors.primary)
        : KsnColors.outlineVariant;
    final radius = BorderRadius.circular(
      rectangular ? KsnRadius.md : KsnRadius.full,
    );
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: background,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: 16,
              vertical: rectangular ? 13 : 9,
            ),
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: border),
            ),
            child: Text(
              label,
              textAlign: rectangular ? TextAlign.center : TextAlign.start,
              style: KsnText.bodyMd
                  .colored(foreground)
                  .copyWith(
                    fontWeight: selected && !sand ? FontWeight.w600 : null,
                  ),
            ),
          ),
        ),
      ),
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
  int _cover = 0;

  @override
  Widget build(BuildContext context) {
    final photos = [Assets.silay, Assets.aerial, Assets.valencia];
    final uploadButton = OutlinedButton(
      onPressed: () => setState(() => _uploaded = true),
      style: OutlinedButton.styleFrom(
        backgroundColor: KsnColors.surface,
        foregroundColor: KsnColors.primary,
        side: const BorderSide(color: KsnColors.outlineVariant),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(KsnRadius.md),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      child: Text(_uploaded ? 'Replace' : 'Upload PDF'),
    );
    final uploadDescription = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('TCT / Tax Dec copy', style: KsnText.titleMd),
        const SizedBox(height: 4),
        Text(
          _uploaded ? 'tct_copy.pdf attached' : 'Required for Verified badge',
          style: KsnText.labelMd.variant,
        ),
      ],
    );
    return Scaffold(
      backgroundColor: KsnColors.surface,
      body: SafeArea(
        child: Column(
          children: [
            const _PostListingHeader(title: 'Photos & pin', step: 2),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 48),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _PostListingProgress(step: 2),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Lot photos (3 of 8)',
                                style: KsnText.titleMd,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'Tap to set cover',
                                style: KsnText.labelMd.variant,
                                textAlign: TextAlign.end,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        GridView.count(
                          crossAxisCount: 2,
                          childAspectRatio: 1.6,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          children: [
                            for (final (i, asset) in photos.indexed)
                              _PostListingPhoto(
                                asset: asset,
                                index: i,
                                selected: _cover == i,
                                onTap: () => setState(() => _cover = i),
                              ),
                            Material(
                              color: KsnColors.surfaceLow,
                              borderRadius: BorderRadius.circular(KsnRadius.md),
                              child: CustomPaint(
                                foregroundPainter: _DashedPhotoBorder(),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(
                                    KsnRadius.md,
                                  ),
                                  onTap: () => showKsnToast(
                                    context,
                                    'Photo picker opens here',
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        Icons.add_a_photo_outlined,
                                        size: 20,
                                        color: KsnColors.primary,
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Add photo',
                                        style: KsnText.bodyMd.colored(
                                          KsnColors.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        Text('Pin lot location', style: KsnText.titleMd),
                        const SizedBox(height: 8),
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(KsnRadius.lg),
                            border: Border.all(color: KsnColors.outlineVariant),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: const AspectRatio(
                            aspectRatio: 2,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                KsnMapCanvas(showPins: false),
                                Center(
                                  child: CircleAvatar(
                                    radius: 20,
                                    backgroundColor: KsnColors.primary,
                                    child: Icon(
                                      Icons.location_on,
                                      size: 18,
                                      color: KsnColors.onPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Pinned: 10.7950° N, 122.9760° E · '
                          'Brgy. Guinhalaran, Silay City',
                          style: KsnText.labelMd.variant,
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'Available utilities & access',
                          style: KsnText.titleMd,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final (i, label) in [
                              'Paved Road',
                              'Electricity',
                              'Water Line',
                              'Fiber Internet',
                            ].indexed)
                              _PostListingOption(
                                label: label,
                                selected: _utils.contains(i),
                                sand: true,
                                onTap: () => setState(
                                  () => _utils.contains(i)
                                      ? _utils.remove(i)
                                      : _utils.add(i),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        KsnCard(
                          color: KsnColors.surfaceLow,
                          padding: const EdgeInsets.all(16),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              if (constraints.maxWidth < 260 ||
                                  MediaQuery.textScalerOf(context).scale(1) >
                                      1.3) {
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    uploadDescription,
                                    const SizedBox(height: 8),
                                    uploadButton,
                                  ],
                                );
                              }
                              return Row(
                                children: [
                                  Expanded(child: uploadDescription),
                                  const SizedBox(width: 12),
                                  uploadButton,
                                ],
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 20),
                        KsnButton(
                          label: 'Publish lot listing',
                          onPressed: () =>
                              context.go('/agent/listing-published'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PostListingPhoto extends StatelessWidget {
  const _PostListingPhoto({
    required this.asset,
    required this.index,
    required this.selected,
    required this.onTap,
  });

  final String asset;
  final int index;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Set photo ${index + 1} as cover',
    button: true,
    selected: selected,
    child: Material(
      borderRadius: BorderRadius.circular(KsnRadius.md),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(asset, fit: BoxFit.cover, excludeFromSemantics: true),
            if (selected)
              Positioned(
                top: 6,
                left: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: KsnColors.primary,
                    borderRadius: BorderRadius.circular(KsnRadius.full),
                  ),
                  child: Text('Cover', style: KsnText.labelMd.onPrimary),
                ),
              ),
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(KsnRadius.md),
                  border: Border.all(
                    color: selected
                        ? KsnColors.primary
                        : KsnColors.outlineVariant,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _DashedPhotoBorder extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final border = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(KsnRadius.md),
        ),
      );
    final paint = Paint()
      ..color = KsnColors.outlineVariant
      ..style = PaintingStyle.stroke;
    for (final metric in border.computeMetrics()) {
      for (double start = 0; start < metric.length; start += 6) {
        canvas.drawPath(metric.extractPath(start, start + 3), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedPhotoBorder oldDelegate) => false;
}

class ListingPublishedScreen extends StatelessWidget {
  const ListingPublishedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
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
          const SizedBox(height: 16),
          KsnCard(
            color: KsnColors.surfaceLow,
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                KsnImage(
                  Assets.silay,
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
                        '₱2,800,000 · 500 sqm',
                        style: KsnText.titleMd.tabular,
                      ),
                      Text(
                        'Brgy. Guinhalaran, Silay City',
                        style: KsnText.labelMd.variant,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          KsnButton(
            label: 'Boost Listing',
            icon: Icons.rocket_launch_outlined,
            onPressed: () =>
                context.pushReplacement('/agent/boost-listing?lot=silay-500'),
          ),
          const SizedBox(height: 8),
          KsnButton(
            label: 'Preview Lot',
            style: KsnButtonStyle.outlined,
            onPressed: () => context.pushReplacement('/property/silay-500'),
          ),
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
    (
      '14-Day Featured',
      'Home carousel + Map pin · ~3,200 views',
      549,
      'Popular',
    ),
    (
      '30-Day Negros Wide',
      'All Negros feeds + push alert · ~6,500 views',
      990,
      null,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final lot = lotById(widget.lotId);
    final plan = _plans[_plan];
    return KsnPage(
      title: 'Boost listing',
      onBack: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/agent/dashboard');
        }
      },
      bottom: _done
          ? KsnButton(
              label: 'Back to Dashboard',
              onPressed: () => context.go('/agent/dashboard'),
            )
          : KsnButton(
              label: 'Promote lot for ${php(plan.$3)}',
              icon: Icons.rocket_launch_outlined,
              onPressed: () => setState(() => _done = true),
            ),
      child: _done
          ? Padding(
              padding: const EdgeInsets.only(top: 48),
              child: Column(
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: const BoxDecoration(
                      color: KsnColors.primaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.rocket_launch,
                      size: 36,
                      color: KsnColors.primary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text('Lot is now Featured!', style: KsnText.headlineMd),
                  const SizedBox(height: 8),
                  Text(
                    'Your Silay 500 sqm lot is now pinned to Featured Negros listings.',
                    textAlign: TextAlign.center,
                    style: KsnText.bodyMd.variant,
                  ),
                ],
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                KsnCard(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      KsnImage(
                        lot.cover,
                        radius: KsnRadius.md,
                        width: 64,
                        height: 64,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Boosting lot',
                              style: KsnText.labelSm.variant,
                            ),
                            Text(
                              '${php(lot.pricePhp)} · ${sqm(lot.areaSqm)}',
                              style: KsnText.titleMd.tabular,
                            ),
                            Text(
                              lot.locationLine,
                              style: KsnText.labelMd.variant,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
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
                          color: _plan == i
                              ? KsnColors.primaryContainer.withValues(
                                  alpha: .35,
                                )
                              : KsnColors.surface,
                          borderRadius: BorderRadius.circular(KsnRadius.md),
                          border: Border.all(
                            color: _plan == i
                                ? KsnColors.primary
                                : KsnColors.outlineVariant,
                            width: _plan == i ? 2 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        p.$1,
                                        style: KsnText.titleMd.copyWith(
                                          fontSize: 15,
                                        ),
                                      ),
                                      if (p.$4 != null) ...[
                                        const SizedBox(width: 8),
                                        KsnPill.sand(p.$4!),
                                      ],
                                    ],
                                  ),
                                  Text(p.$2, style: KsnText.labelSm.variant),
                                ],
                              ),
                            ),
                            Text(
                              php(p.$3),
                              style: KsnText.titleMd.tabular.colored(
                                KsnColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                KsnCard(
                  color: KsnColors.surfaceLow,
                  child: Row(
                    children: [
                      const Icon(Icons.trending_up, color: KsnColors.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Estimated reach',
                          style: KsnText.bodyMd.variant,
                        ),
                      ),
                      Text(
                        [
                          '2.5x views (~1,500 buyers)',
                          '4x views (~3,200 buyers)',
                          '8x views (~6,500 buyers)',
                        ][_plan],
                        style: KsnText.labelLg,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Text('Payment method', style: KsnText.titleMd),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final (i, t) in ['GCash', 'Maya', 'Card'].indexed)
                      KsnChip(
                        t,
                        selected: _pay == i,
                        onTap: () => setState(() => _pay = i),
                      ),
                  ],
                ),
              ],
            ),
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
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t, style: KsnText.labelLg),
                Text(s, style: KsnText.labelSm.variant),
              ],
            ),
          ),
          Text(amt, style: KsnText.labelLg.tabular),
        ],
      ),
    );
    return KsnPage(
      title: 'Billing & plan',
      onBack: () => context.pop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          KsnCard(
            color: KsnColors.primary,
            borderColor: KsnColors.primary,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.workspace_premium, color: Colors.white),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _pro ? 'Kogihan Pro Agent' : 'Starter Agent Plan',
                        style: KsnText.titleMd.onPrimary,
                      ),
                    ),
                    KsnPill(_pro ? 'Active' : 'Free tier'),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _pro ? '₱499 / mo' : '₱0 / mo',
                  style: KsnText.headlineLg.tabular.onPrimary,
                ),
                Text(
                  _pro ? 'Renews Dec 24, 2026' : 'Up to 3 active lots',
                  style: KsnText.labelMd.colored(Colors.white70),
                ),
                const SizedBox(height: 12),
                for (final b
                    in _pro
                        ? [
                            'Unlimited active lot listings (6/∞ used)',
                            '20% off Featured listing boosts',
                            'Priority PRC Verified badge in search',
                          ]
                        : [
                            'Up to 3 active lot listings',
                            'Standard listing boost rates',
                            'Standard search placement',
                          ])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text(
                      '• $b',
                      style: KsnText.bodyMd.colored(Colors.white),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          KsnTabBarLite(
            tabs: const ['Free · ₱0', 'Pro · ₱499/mo'],
            index: _pro ? 1 : 0,
            onChanged: (i) => setState(() => _pro = i == 1),
          ),
          const SizedBox(height: 24),
          Text('Linked payout & billing', style: KsnText.headlineSm),
          const SizedBox(height: 8),
          KsnCard(
            child: Row(
              children: [
                const Icon(
                  Icons.account_balance_wallet_outlined,
                  color: KsnColors.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('GCash · •••• 4821', style: KsnText.labelLg),
                      Text(
                        'Clarisse Santos · Instant payout',
                        style: KsnText.labelSm.variant,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Text('Recent receipts', style: KsnText.headlineSm),
              ),
              Text('Last 30 days', style: KsnText.labelMd.variant),
            ],
          ),
          receipt(
            '14-Day Featured · Silay Lot',
            'Dec 1 · Paid via GCash',
            '-₱549',
          ),
          const KsnDivider(),
          receipt('Pro Agent Monthly Plan', 'Nov 24 · Paid via GCash', '-₱499'),
          const KsnDivider(),
          receipt(
            '7-Day Spotlight · Bacolod Lot',
            'Nov 12 · Paid via Maya',
            '-₱299',
          ),
          const SizedBox(height: 16),
          KsnButton(
            label: 'Boost a listing',
            icon: Icons.rocket_launch_outlined,
            onPressed: () => context.push('/agent/boost-listing?lot=silay-500'),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Agent profile ─────────────────────────

class AgentProfileScreen extends ConsumerStatefulWidget {
  const AgentProfileScreen({super.key});
  @override
  ConsumerState<AgentProfileScreen> createState() => _AgentProfileScreenState();
}

enum _SellerBadge { verified, owner, unverified }

enum _SellerPath { broker, salesperson, owner }

class _AgentProfileScreenState extends ConsumerState<AgentProfileScreen> {
  final _name = TextEditingController(text: 'Clarisse Santos');
  final _agency = TextEditingController(text: 'Silay Realty');
  final _coverage = TextEditingController(
    text: 'Silay City, Talisay, Bacolod City',
  );
  final _phone = TextEditingController(text: '+63 918 442 7810');
  final _bio = TextEditingController(
    text:
        'Helping buyers find titled agricultural and residential lots '
        'across Negros Occidental since 2018.',
  );
  final _license = TextEditingController();
  final _accreditation = TextEditingController();
  final _supervisor = TextEditingController();
  final _dhsud = TextEditingController();
  final _expiry = TextEditingController();
  _SellerBadge _badge = _SellerBadge.verified;
  _SellerPath _path = _SellerPath.broker;
  bool _showUpdate = false;
  bool _sms = true;

  bool get _isOwner =>
      _badge == _SellerBadge.owner ||
      (_badge == _SellerBadge.unverified && _path == _SellerPath.owner);

  @override
  void dispose() {
    for (final controller in [
      _name,
      _agency,
      _coverage,
      _phone,
      _bio,
      _license,
      _accreditation,
      _supervisor,
      _dhsud,
      _expiry,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _previewOnly(String action) =>
      showKsnToast(context, '$action is not available in this preview');

  Widget _statusRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(label, style: KsnText.bodyMd.variant)),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: KsnText.labelLg.tabular,
          ),
        ),
      ],
    ),
  );

  Widget _callout(String title, String message) => KsnCard(
    color: KsnColors.surfaceLow,
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.info_outline, size: 16, color: KsnColors.onSurface),
            const SizedBox(width: 6),
            Expanded(child: Text(title, style: KsnText.titleMd)),
          ],
        ),
        const SizedBox(height: 4),
        Text(message, style: KsnText.bodyMd.variant),
      ],
    ),
  );

  Widget _document(String label) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: KsnCard(
      color: KsnColors.surface,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Expanded(child: Text(label, style: KsnText.labelMd)),
          TextButton(
            onPressed: () => _previewOnly('Document upload'),
            child: const Text('Upload'),
          ),
        ],
      ),
    ),
  );

  Widget _field(
    String label,
    TextEditingController controller, {
    String? hint,
    int maxLines = 1,
    TextInputType? keyboardType,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: KsnTextField(
      label: label,
      controller: controller,
      hint: hint,
      maxLines: maxLines,
      keyboardType: keyboardType,
    ),
  );

  Widget _proofInputs() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (_isOwner) ...[
        _document('Gov’t ID'),
        _document('Transfer Certificate of Title (TCT)'),
        _document('Latest Tax Declaration / RPT'),
      ] else ...[
        if (_badge == _SellerBadge.unverified &&
            _path == _SellerPath.salesperson) ...[
          _field('PRC Accreditation No.', _accreditation),
          _field('Supervising Broker PRC No.', _supervisor),
        ] else
          _field('PRC License No.', _license),
        _field('DHSUD Registration No.', _dhsud),
        _field('Valid until', _expiry, hint: 'e.g. Dec 2027'),
        _document(
          _badge == _SellerBadge.unverified && _path == _SellerPath.salesperson
              ? 'PRC Accreditation ID / Resolution'
              : 'PRC ID / Certificate',
        ),
        _document('DHSUD Registration'),
      ],
    ],
  );

  Widget _trustCard() {
    final title = switch (_badge) {
      _SellerBadge.verified => 'PRC Verified',
      _SellerBadge.owner => 'Direct Owner',
      _SellerBadge.unverified => 'Unverified',
    };
    return KsnCard(
      color: KsnColors.secondaryContainer.withValues(alpha: .35),
      borderColor: KsnColors.warmSand,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('Accreditation & trust', style: KsnText.titleMd),
              KsnPill(title),
            ],
          ),
          const SizedBox(height: 12),
          if (_badge == _SellerBadge.verified) ...[
            _statusRow('PRC License No.', '0024819'),
            _statusRow('DHSUD Reg. No.', 'R6-B-0412'),
            _statusRow('Valid until', 'Dec 2027'),
          ] else if (_badge == _SellerBadge.owner) ...[
            _statusRow('Gov’t ID Check', 'PhilSys Verified'),
            _statusRow('Title Ownership', 'Matches TCT'),
            const SizedBox(height: 10),
            _callout(
              'Direct Owner',
              'Owner identity checked. Upload a TCT per listing to earn '
                  'the Verified badge.',
            ),
          ] else ...[
            _callout(
              'Verification required',
              'Submit your credentials or owner proof to request verification '
                  'and build buyer trust.',
            ),
            const SizedBox(height: 16),
            Text('Choose seller path', style: KsnText.labelMd),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (path, label) in [
                  (_SellerPath.broker, 'Broker'),
                  (_SellerPath.salesperson, 'Salesperson'),
                  (_SellerPath.owner, 'Direct Owner'),
                ])
                  KsnChip(
                    label,
                    selected: _path == path,
                    onTap: () => setState(() => _path = path),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _proofInputs(),
            const SizedBox(height: 12),
            KsnButton(
              label: 'Submit for verification',
              onPressed: () => _previewOnly('Verification submission'),
            ),
          ],
          if (_badge != _SellerBadge.unverified) ...[
            const SizedBox(height: 12),
            const KsnDivider(),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => setState(() => _showUpdate = !_showUpdate),
                child: Text(
                  _badge == _SellerBadge.owner
                      ? 'Update owner proof'
                      : 'Renew or update',
                ),
              ),
            ),
            if (_showUpdate) _proofInputs(),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final description = _badge == _SellerBadge.unverified
        ? switch (_path) {
            _SellerPath.broker => 'Broker · Verification needed',
            _SellerPath.salesperson => 'Salesperson · Verification needed',
            _SellerPath.owner => 'Direct Property Owner · Verification needed',
          }
        : _isOwner
        ? 'Direct Property Owner · Silay City'
        : 'Licensed Real Estate Broker · Silay Realty';
    return KsnPage(
      title: 'Agent profile',
      onBack: () => context.pop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Preview seller badge state', style: KsnText.labelMd.variant),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 8,
            children: [
              for (final (badge, label) in [
                (_SellerBadge.verified, 'PRC Verified'),
                (_SellerBadge.owner, 'Direct Owner'),
                (_SellerBadge.unverified, 'Unverified'),
              ])
                KsnChip(
                  label,
                  selected: _badge == badge,
                  onTap: () => setState(() {
                    _badge = badge;
                    _showUpdate = false;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 20),
          AgentProfileSummary(
            verified: _badge == _SellerBadge.verified,
            description: description,
            nameController: _name,
          ),
          const SizedBox(height: 20),
          _trustCard(),
          const SizedBox(height: 24),
          Text(
            _isOwner ? 'Seller & contact details' : 'Brokerage details',
            style: KsnText.titleMd,
          ),
          const SizedBox(height: 16),
          _field('Full name (as shown on ID)', _name),
          if (!_isOwner) _field('Agency / Brokerage name', _agency),
          _field(
            _isOwner ? 'Property location(s)' : 'Coverage areas',
            _coverage,
          ),
          _field(
            _isOwner ? 'Phone / Viber' : 'Office phone / Viber',
            _phone,
            keyboardType: TextInputType.phone,
          ),
          _field('Short bio', _bio, maxLines: 3),
          KsnCard(
            color: KsnColors.surfaceLow,
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _sms,
              onChanged: (value) => setState(() => _sms = value),
              title: Text('Instant lead SMS alerts', style: KsnText.titleMd),
              subtitle: Text(
                'Notify on new buyer inquiries & bookings',
                style: KsnText.labelSm.variant,
              ),
            ),
          ),
          const SizedBox(height: 16),
          KsnButton(
            label: _isOwner ? 'Save owner profile' : 'Save agent profile',
            onPressed: () => _previewOnly('Profile saving'),
          ),
          const SizedBox(height: 16),
          KsnButton(
            label: 'Switch to buyer account',
            style: KsnButtonStyle.outlined,
            onPressed: () {
              ref.read(roleProvider.notifier).set(UserRole.buyer);
              context.go('/buyer/home');
            },
          ),
        ],
      ),
    );
  }
}

@visibleForTesting
class AgentProfileSummary extends StatelessWidget {
  const AgentProfileSummary({
    super.key,
    required this.verified,
    required this.description,
    this.nameController,
  });

  final bool verified;
  final String description;
  final TextEditingController? nameController;

  @override
  Widget build(BuildContext context) => KsnCard(
    color: KsnColors.surfaceLow,
    child: Row(
      children: [
        const KsnAvatar(asset: Assets.clarisse, size: 56),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: nameController == null
                        ? Text('Clarisse Santos', style: KsnText.titleMd)
                        : TextField(
                            controller: nameController,
                            style: KsnText.titleMd,
                            decoration: const InputDecoration(
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              filled: false,
                              hintText: 'Full name',
                            ),
                          ),
                  ),
                  if (verified) ...[
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.verified,
                      size: 16,
                      color: KsnColors.primary,
                    ),
                  ],
                ],
              ),
              Text(description, style: KsnText.bodyMd.variant),
              Text(
                '4.9 ★ (28 buyer reviews)',
                style: KsnText.labelMd.colored(KsnColors.primary),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
