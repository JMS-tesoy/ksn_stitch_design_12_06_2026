import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/mock_data.dart';
import '../../models/models.dart';
import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_widgets.dart';

/// Small lot summary row used in many account screens.
class LotSummary extends StatelessWidget {
  const LotSummary({
    super.key,
    required this.lot,
    this.onTap,
    this.trailing,
    this.size = 64,
  });
  final LotListing lot;
  final VoidCallback? onTap;
  final Widget? trailing;
  final double size;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Row(
      children: [
        KsnImage(lot.cover, radius: KsnRadius.md, width: size, height: size),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${php(lot.pricePhp)} · ${sqm(lot.areaSqm)}',
                style: KsnText.titleMd.copyWith(fontSize: 15).tabular,
              ),
              Text(
                lot.locationLine,
                style: KsnText.labelMd.variant,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

// ───────────────────────── Saved lots ─────────────────────────

class SavedLotsScreen extends ConsumerStatefulWidget {
  const SavedLotsScreen({super.key});
  @override
  ConsumerState<SavedLotsScreen> createState() => _SavedLotsScreenState();
}

class _SavedLotsScreenState extends ConsumerState<SavedLotsScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(savedLotsProvider);
    final all = lots.where((l) => saved.contains(l.id)).toList();
    final shown = all
        .where(
          (l) =>
              _tab == 0 || (_tab == 1) == (l.province == 'Negros Occidental'),
        )
        .toList();
    final occ = all.where((l) => l.province == 'Negros Occidental').length;
    final tabs = [
      'All (${all.length})',
      'Occidental ($occ)',
      'Oriental (${all.length - occ})',
    ];
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, kDockInset + 24),
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text('Saved lots', style: KsnText.headlineMd),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      constraints: const BoxConstraints(minWidth: 28),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 5,
                      ),
                      decoration: const BoxDecoration(
                        color: KsnColors.primaryContainer,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '${all.length}',
                        textAlign: TextAlign.center,
                        style: KsnText.labelSm.colored(
                          KsnColors.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: () => context.go('/buyer/map'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: KsnColors.onSurface,
                  side: const BorderSide(color: KsnColors.outlineVariant),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(KsnRadius.md),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  minimumSize: const Size(0, 40),
                ),
                child: Text('Map view', style: KsnText.labelMd),
              ),
            ],
          ),
          const SizedBox(height: 16),
          KsnCard(
            color: KsnColors.secondaryContainer.withValues(alpha: .5),
            borderColor: KsnColors.warmSand,
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: const BoxDecoration(
                    color: KsnColors.primary,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.trending_down,
                    color: KsnColors.onPrimary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '1 price drop this week',
                        style: KsnText.bodyLg.weight(FontWeight.w500),
                      ),
                      Text(
                        'Valencia Highland Lot reduced by ₱150,000',
                        style: KsnText.bodyMd,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < tabs.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  KsnChip(
                    tabs[i],
                    compact: true,
                    selected: i == _tab,
                    onTap: () => setState(() => _tab = i),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          KsnCard(
            color: KsnColors.surfaceLow,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            onTap: () => context.push('/compare-lots'),
            child: Row(
              children: [
                const Icon(
                  Icons.compare_arrows,
                  color: KsnColors.primary,
                  size: 18,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Compare lots side-by-side',
                    style: KsnText.titleMd.copyWith(fontSize: 15),
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
          const SizedBox(height: 16),
          for (final l in shown) ...[
            _SavedCard(lot: l),
            const SizedBox(height: 16),
          ],
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Text(
                  'No saved lots yet.',
                  style: KsnText.bodyMd.variant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SavedCard extends ConsumerWidget {
  const _SavedCard({required this.lot});
  final LotListing lot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final extra = lot.id == 'silay-500'
        ? 'Site visit confirmed: Wed, Dec 9 · 10:30 AM'
        : lot.detail;
    final badge = switch (lot.id) {
      'bacolod-1200' => 'Corner Lot',
      _ => lot.tag ?? '',
    };
    final barangay = lot.id == 'silay-500'
        ? 'Brgy. ${lot.barangay}'
        : lot.barangay;
    return Container(
      decoration: BoxDecoration(
        color: KsnColors.surfaceLow,
        borderRadius: BorderRadius.circular(KsnRadius.lg),
        border: Border.all(color: KsnColors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              Image.asset(lot.cover, width: double.infinity),
              Positioned(
                left: 12,
                top: 12,
                child: lot.tag == 'Price Reduced'
                    ? KsnPill.sand(badge)
                    : KsnPill(
                        badge,
                        bg: KsnColors.primary,
                        fg: KsnColors.onPrimary,
                      ),
              ),
              Positioned(
                right: 12,
                top: 12,
                child: KsnFavoriteButton(
                  saved: true,
                  onTap: () =>
                      ref.read(savedLotsProvider.notifier).toggle(lot.id),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(
                      php(lot.pricePhp),
                      style: KsnText.headlineSm.tabular.colored(
                        KsnColors.primary,
                      ),
                    ),
                    Text(
                      '${php(lot.pricePerSqm)} / sqm',
                      style: KsnText.labelMd.variant.tabular,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${lot.shortLabel} · $barangay, ${lot.cityShort}',
                  style: KsnText.titleMd,
                ),
                const SizedBox(height: 4),
                Text(
                  extra,
                  style: KsnText.labelMd.colored(
                    lot.id == 'silay-500'
                        ? KsnColors.primary
                        : KsnColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Material(
                        color: KsnColors.surface,
                        borderRadius: BorderRadius.circular(KsnRadius.md),
                        child: KsnButton(
                          label: 'View details',
                          style: KsnButtonStyle.outlined,
                          height: 44,
                          onPressed: () => context.push('/property/${lot.id}'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: KsnButton(
                        label: 'Schedule visit',
                        height: 44,
                        onPressed: () =>
                            context.push('/property/${lot.id}/schedule-visit'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Compare lots ─────────────────────────

class CompareLotsScreen extends StatefulWidget {
  const CompareLotsScreen({super.key});
  @override
  State<CompareLotsScreen> createState() => _CompareLotsScreenState();
}

class _CompareLotsScreenState extends State<CompareLotsScreen> {
  int _pair = 0;
  static const _pairs = [
    ('silay-500', 'bacolod-1200'),
    ('silay-500', 'valencia-750'),
  ];

  static const _extras = {
    'silay-500': [
      '18m cemented road',
      'Water, Power, Fiber',
      'Cash / Bank / Pag-IBIG',
    ],
    'bacolod-1200': [
      '22m corner lot',
      'Water, Power, Gated',
      'Cash / Bank Loan',
    ],
    'valencia-750': ['Barangay road access', 'Water, Power', 'Cash / In-house'],
  };

  @override
  Widget build(BuildContext context) {
    final a = lotById(_pairs[_pair].$1), b = lotById(_pairs[_pair].$2);
    final cheaper = a.pricePerSqm <= b.pricePerSqm ? a : b;
    final rows = <(String, String, String)>[
      (
        'Price per sqm',
        '${php(a.pricePerSqm)} / sqm${cheaper == a ? ' ✓' : ''}',
        '${php(b.pricePerSqm)} / sqm${cheaper == b ? ' ✓' : ''}',
      ),
      (
        'Title status',
        a.titleStatus == TitleStatus.clean
            ? 'Clean Title (TCT)'
            : 'Tax Declaration',
        b.titleStatus == TitleStatus.clean
            ? 'Clean Title (TCT)'
            : 'Tax Declaration',
      ),
      ('Road frontage', _extras[a.id]![0], _extras[b.id]![0]),
      ('Utilities', _extras[a.id]![1], _extras[b.id]![1]),
      ('Payment options', _extras[a.id]![2], _extras[b.id]![2]),
    ];
    return KsnPage(
      title: 'Compare lots',
      subtitle: '2 selected',
      onBack: () => context.pop(),
      bottom: Row(
        children: [
          Expanded(
            child: KsnButton(
              label: 'Visit ${a.cityShort} lot',
              style: KsnButtonStyle.outlined,
              onPressed: () => context.push('/property/${a.id}/schedule-visit'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: KsnButton(
              label: 'Visit ${b.cityShort} lot',
              onPressed: () => context.push('/property/${b.id}/schedule-visit'),
            ),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              for (var i = 0; i < _pairs.length; i++) ...[
                KsnChip(
                  ['Silay vs. Bacolod', 'Silay vs. Valencia'][i],
                  selected: _pair == i,
                  onTap: () => setState(() => _pair = i),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(width: 0),
              Expanded(child: _head(a)),
              const SizedBox(width: 12),
              Expanded(child: _head(b)),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(KsnRadius.lg),
              border: Border.all(color: KsnColors.outlineVariant),
            ),
            child: Column(
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    color: i.isEven ? KsnColors.surfaceLow : null,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(rows[i].$1, style: KsnText.labelSm.variant),
                        const SizedBox(height: 4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                rows[i].$2,
                                style: KsnText.labelLg.tabular,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                rows[i].$3,
                                style: KsnText.labelLg.tabular,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _head(LotListing l) => GestureDetector(
    onTap: () => context.push('/property/${l.id}'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: 4 / 3,
          child: KsnImage(
            l.cover,
            radius: KsnRadius.md,
            width: double.infinity,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '${l.cityShort} · ${sqm(l.areaSqm)}',
          style: KsnText.labelMd.variant,
        ),
        Text(
          php(l.pricePhp),
          style: KsnText.titleMd.tabular.colored(KsnColors.primary),
        ),
      ],
    ),
  );
}

// ───────────────────────── Messages ─────────────────────────

class MessagesScreen extends ConsumerStatefulWidget {
  const MessagesScreen({super.key, this.isAgent = false});
  final bool isAgent;

  @override
  ConsumerState<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends ConsumerState<MessagesScreen> {
  final _c = TextEditingController();
  final _scroll = ScrollController();
  int _selected = 0;
  final _extra = <String>[];

  bool get isAgent => widget.isAgent;

  @override
  void dispose() {
    _c.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send() {
    final t = _c.text.trim();
    if (t.isEmpty) return;
    setState(() => _extra.add(t));
    _c.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: KsnMotion.surface,
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _showChats() {
    ref.read(messageThreadVisibleProvider(isAgent).notifier).state = false;
  }

  void _showThread() {
    ref.read(messageThreadVisibleProvider(isAgent).notifier).state = true;
  }

  @override
  Widget build(BuildContext context) {
    final t = threads[_selected];
    final showThread = ref.watch(messageThreadVisibleProvider(isAgent));
    final agent = agentById(t.agentId);
    final lot = lotById(t.lotId);
    final contactName = isAgent
        ? 'Juan D.'
        : '${agent.name.split(' ').first} ${agent.name.split(' ').last[0]}.';
    final greeting =
        'Hi ${agent.name.split(' ').first}, I\'m interested in the '
        '${sqm(lot.areaSqm)} lot in Brgy. ${lot.barangay}.';
    final question = t.id == threads.first.id
        ? '$greeting Is it still available? Could we visit on Dec 9 at '
              '10:30 AM?'
        : '$greeting Could you share more details about the lot?';
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                spacing: 6,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () {
                          if (showThread) {
                            _showChats();
                          } else {
                            context.go(
                              isAgent ? '/agent/dashboard' : '/buyer/home',
                            );
                          }
                        },
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: KsnColors.surfaceLow,
                            border: Border.all(color: KsnColors.outlineVariant),
                          ),
                          child: const Icon(Icons.arrow_back, size: 18),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Messages',
                          style: KsnText.headlineSm,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isAgent) ...[
                        const SizedBox(width: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: KsnColors.secondaryContainer,
                            borderRadius: BorderRadius.circular(KsnRadius.full),
                          ),
                          child: Text(
                            'Agent',
                            style: KsnText.labelSm.colored(
                              KsnColors.onSecondaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      _chatChip(
                        'Chats (${threads.length})',
                        selected: !showThread,
                        onTap: _showChats,
                      ),
                      _chatChip(
                        contactName,
                        selected: showThread,
                        onTap: _showThread,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const KsnDivider(),
          if (!showThread)
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, kDockInset + 24),
                itemCount: threads.length,
                separatorBuilder: (_, _) => const KsnDivider(),
                itemBuilder: (context, i) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: KsnAvatar(
                    asset: isAgent
                        ? null
                        : agentById(threads[i].agentId).avatarAsset,
                    initials: 'JD',
                    size: 40,
                  ),
                  title: Text(
                    isAgent
                        ? 'Juan D. · ${lotById(threads[i].lotId).cityShort}'
                        : agentById(threads[i].agentId).name,
                    style: KsnText.labelLg,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    threads[i].lastMessage,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Text(
                    threads[i].time,
                    style: KsnText.labelSm.variant,
                  ),
                  onTap: () {
                    if (i != _selected) {
                      setState(() {
                        _selected = i;
                        _extra.clear();
                        _c.clear();
                      });
                    }
                    _showThread();
                  },
                ),
              ),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: KsnCard(
                color: KsnColors.surfaceLow,
                padding: const EdgeInsets.all(7),
                onTap: () => context.push('/property/${lot.id}'),
                child: LotSummary(
                  lot: lot,
                  size: 56,
                  trailing: Text(
                    'View',
                    style: KsnText.labelSm.colored(KsnColors.primary),
                  ),
                ),
              ),
            ),
            const KsnDivider(),
            Expanded(
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                children: [
                  Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: KsnColors.surfaceLow,
                        borderRadius: BorderRadius.circular(KsnRadius.full),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        child: Text('Today', style: KsnText.labelSm.variant),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _bubble(question, !isAgent, '10:12 AM', null),
                  _bubble(t.lastMessage, isAgent, '10:15 AM', agent),
                  for (final m in _extra)
                    _bubble(m, true, 'Now', isAgent ? agent : null),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                children: [
                  const KsnDivider(),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 40,
                          child: TextField(
                            controller: _c,
                            onSubmitted: (_) => _send(),
                            style: KsnText.bodyMd,
                            decoration: InputDecoration(
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              hintText: isAgent
                                  ? 'Reply to Juan…'
                                  : 'Message ${contactName.split(' ').first}…',
                              fillColor: KsnColors.surfaceLow,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(
                                  KsnRadius.full,
                                ),
                                borderSide: const BorderSide(
                                  color: KsnColors.outlineVariant,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(
                                  KsnRadius.full,
                                ),
                                borderSide: const BorderSide(
                                  color: KsnColors.outlineVariant,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(
                                  KsnRadius.full,
                                ),
                                borderSide: const BorderSide(
                                  color: KsnColors.primary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 40,
                        height: 40,
                        child: IconButton(
                          onPressed: _send,
                          tooltip: 'Send message',
                          padding: EdgeInsets.zero,
                          iconSize: 17,
                          style: IconButton.styleFrom(
                            backgroundColor: KsnColors.primary,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.send),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _chatChip(
    String label, {
    required bool selected,
    required VoidCallback onTap,
  }) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(KsnRadius.full),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: selected ? KsnColors.primary : KsnColors.surfaceLow,
        border: Border.all(
          color: selected ? KsnColors.primary : KsnColors.outlineVariant,
        ),
        borderRadius: BorderRadius.circular(KsnRadius.full),
      ),
      child: Text(
        label,
        style: KsnText.labelSm.colored(
          selected ? Colors.white : KsnColors.onSurface,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    ),
  );

  Widget _bubble(String text, bool mine, String time, Agent? sender) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (!mine) ...[
          if (isAgent)
            const KsnAvatar(initials: 'JD', size: 28)
          else if (sender != null)
            KsnAvatar(asset: sender.avatarAsset, size: 28),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: mine ? KsnColors.primary : KsnColors.surfaceContainer,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(KsnRadius.lg),
                    topRight: const Radius.circular(KsnRadius.lg),
                    bottomLeft: Radius.circular(mine ? KsnRadius.lg : 4),
                    bottomRight: Radius.circular(mine ? 4 : KsnRadius.lg),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      text,
                      style: KsnText.bodyMd.colored(
                        mine ? Colors.white : KsnColors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        time,
                        style: KsnText.labelSm.colored(
                          mine
                              ? Colors.white.withValues(alpha: .8)
                              : KsnColors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (mine) ...[
          const SizedBox(width: 8),
          if (sender != null)
            KsnAvatar(asset: sender.avatarAsset, size: 28)
          else
            const KsnAvatar(initials: 'JD', size: 28),
        ],
      ],
    ),
  );
}

// ───────────────────────── Profile ─────────────────────────

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(savedLotsProvider);
    final recent = [lots[0], lots[1], lots[3]];
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, kDockInset + 24),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Profile', style: KsnText.headlineMd),
              KsnIconButton(
                Icons.settings_outlined,
                filled: true,
                onTap: () => context.push('/profile/settings'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const KsnAvatar(initials: 'JD', size: 72),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Juan Dela Cruz', style: KsnText.headlineSm),
                    Row(
                      children: [
                        const Icon(
                          Icons.verified,
                          size: 16,
                          color: KsnColors.primary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Buyer · Negros Occidental',
                          style: KsnText.labelMd.variant,
                        ),
                      ],
                    ),
                    Text(
                      'Member since Nov 2024',
                      style: KsnText.labelSm.colored(KsnColors.outline),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => context.push('/profile/edit'),
                child: Text(
                  'Edit',
                  style: KsnText.labelLg.colored(KsnColors.primary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              KsnPill(' Phone verified'.trim(), icon: Icons.phone_iphone),
              const SizedBox(width: 8),
              const KsnPill('Email verified', icon: Icons.mail_outline),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _stat('${saved.length}', 'Saved lots'),
              const SizedBox(width: 12),
              _stat('2', 'Site visits'),
              const SizedBox(width: 12),
              _stat('3', 'Inquiries'),
            ],
          ),
          const SizedBox(height: 24),
          KsnCard(
            color: KsnColors.surfaceLow,
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.account_balance_wallet_outlined,
                      color: KsnColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('Buyer profile', style: KsnText.titleMd),
                    ),
                    GestureDetector(
                      onTap: () => context.push('/profile/edit'),
                      child: Text(
                        'Update',
                        style: KsnText.labelMd.colored(KsnColors.primary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _kv('Target budget', '₱1.5M – ₱5.0M'),
                _kv('Preferred size', '300 – 1,000 sqm'),
                _kv('Payment plan', 'Bank / Pag-IBIG'),
                _kv('Priority cities', 'Silay, Bacolod'),
              ],
            ),
          ),
          const SizedBox(height: 24),
          KsnSectionHeader(
            'Recently saved lots',
            action: 'View all (${saved.length})',
            onAction: () => context.go('/buyer/saved'),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 188,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: recent.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (c, i) => GestureDetector(
                onTap: () => c.push('/property/${recent[i].id}'),
                child: SizedBox(
                  width: 150,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AspectRatio(
                        aspectRatio: 4 / 3,
                        child: KsnImage(
                          recent[i].cover,
                          radius: KsnRadius.md,
                          width: double.infinity,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        php(recent[i].pricePhp),
                        style: KsnText.titleMd.copyWith(fontSize: 15).tabular,
                      ),
                      Text(
                        '${sqm(recent[i].areaSqm)} · ${recent[i].cityShort}',
                        style: KsnText.labelSm.variant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text('Activity & alerts', style: KsnText.headlineSm),
          const SizedBox(height: 8),
          _group([
            KsnListRow(
              icon: Icons.calendar_today_outlined,
              title: 'Scheduled site visits',
              subtitle: 'Next: Wed, Dec 9 · Silay City',
              onTap: () => context.push('/profile/visits'),
            ),
            KsnListRow(
              icon: Icons.forum_outlined,
              title: 'Sent inquiries & offers',
              subtitle: '3 active threads · 1 new reply',
              onTap: () => context.push('/buyer/inquiries'),
            ),
            KsnListRow(
              icon: Icons.verified_user_outlined,
              title: 'My reservations',
              subtitle: '1 active hold · 5 days left',
              onTap: () => context.push('/buyer/reservations'),
            ),
            KsnListRow(
              icon: Icons.notifications_active_outlined,
              title: 'Saved search alerts',
              subtitle: 'Silay & Bacolod · Instant push',
              onTap: () => context.push('/profile/settings'),
            ),
          ]),
          const SizedBox(height: 24),
          Text('Preferences & guide', style: KsnText.headlineSm),
          const SizedBox(height: 8),
          _group([
            KsnListRow(
              icon: Icons.tune,
              title: 'Land preferences',
              subtitle: 'Residential · ₱1.5M–₱5M · Clean Title',
              onTap: () => context.push('/profile/edit'),
            ),
            KsnListRow(
              icon: Icons.menu_book_outlined,
              title: 'Negros land buying guide',
              subtitle: 'TCT check, DAR clearance & transfer taxes',
              onTap: () => context.push('/buying-guide'),
            ),
            KsnListRow(
              icon: Icons.support_agent,
              title: 'Help & KSN support',
              subtitle: 'Report a listing or verify an agent',
              onTap: () =>
                  showKsnToast(context, 'KSN support: 8 AM – 6 PM PHT'),
            ),
          ]),
          const SizedBox(height: 24),
          KsnButton(
            label: 'Log out',
            style: KsnButtonStyle.outlined,
            icon: Icons.logout,
            onPressed: () => context.go('/auth'),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
              'Kogihan Sa Negros v2.4 · Verified Land Marketplace',
              style: KsnText.labelSm.colored(KsnColors.outline),
            ),
          ),
        ],
      ),
    );
  }

  Widget _group(List<Widget> rows) => Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(KsnRadius.lg),
      border: Border.all(color: KsnColors.outlineVariant),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const KsnDivider(),
          rows[i],
        ],
      ],
    ),
  );

  Widget _stat(String v, String l) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(KsnRadius.lg),
        border: Border.all(color: KsnColors.outlineVariant),
      ),
      child: Column(
        children: [
          Text(v, style: KsnText.headlineMd.tabular.colored(KsnColors.primary)),
          Text(l, style: KsnText.labelSm.variant),
        ],
      ),
    ),
  );

  Widget _kv(String k, String v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(k, style: KsnText.bodyMd.variant),
        Text(v, style: KsnText.labelLg.copyWith(fontSize: 14).tabular),
      ],
    ),
  );
}

// ───────────────────────── Edit profile ─────────────────────────

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});
  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  String _contact = 'In-app chat';
  String _province = 'Negros Occidental';
  final _cities = {'Silay City', 'Bacolod City'};
  String _goal = 'Residential';
  String _budget = '₱1.5M – ₱5.0M';
  String _payment = 'Bank / Pag-IBIG';

  Widget _chips(
    List<String> opts,
    bool Function(String) sel,
    void Function(String) tap,
  ) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final o in opts)
        KsnChip(o, selected: sel(o), onTap: () => setState(() => tap(o))),
    ],
  );

  Widget _verifyRow(String label, String? action, {bool verified = true}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(
              verified ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 20,
              color: verified ? KsnColors.primary : KsnColors.outline,
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(label, style: KsnText.bodyMd)),
            if (verified)
              const KsnPill('Verified')
            else
              GestureDetector(
                onTap: () => showKsnToast(context, 'Choose an ID to upload'),
                child: Text(
                  action!,
                  style: KsnText.labelMd.colored(KsnColors.primary),
                ),
              ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => KsnPage(
    title: 'Edit profile',
    onBack: () => context.pop(),
    bottom: KsnButton(
      label: 'Save changes',
      onPressed: () {
        showKsnToast(context, 'Profile & preferences updated!');
        context.pop();
      },
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: Column(
            children: [
              const KsnAvatar(initials: 'JD', size: 88),
              TextButton(
                onPressed: () =>
                    showKsnToast(context, 'Photo picker coming soon'),
                child: Text(
                  'Change photo',
                  style: KsnText.labelMd.colored(KsnColors.primary),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        KsnCard(
          color: KsnColors.surfaceLow,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Buyer verification', style: KsnText.titleMd),
                  ),
                  Text('2 of 3 complete', style: KsnText.labelMd.variant),
                ],
              ),
              const SizedBox(height: 8),
              _verifyRow('Mobile number (+63 917 555 0148)', null),
              _verifyRow('Email (juan@negrosland.ph)', null),
              _verifyRow(
                'Government ID (optional)',
                'Upload ID',
                verified: false,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text('Personal details', style: KsnText.headlineSm),
        const SizedBox(height: 12),
        const KsnTextField(label: 'Full name', initialValue: 'Juan Dela Cruz'),
        const SizedBox(height: 12),
        const KsnTextField(
          label: 'Email',
          initialValue: 'juan@negrosland.ph',
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 12),
        const KsnTextField(
          label: 'Phone number',
          initialValue: '+63 917 555 0148',
          keyboardType: TextInputType.phone,
        ),
        const SizedBox(height: 12),
        const KsnTextField(
          label: 'Current city / municipality',
          initialValue: 'Bacolod City',
        ),
        const SizedBox(height: 12),
        Text('Preferred contact method', style: KsnText.labelMd.variant),
        const SizedBox(height: 6),
        _chips(
          ['In-app chat', 'Viber / WhatsApp', 'SMS / Call'],
          (o) => _contact == o,
          (o) => _contact = o,
        ),
        const SizedBox(height: 24),
        Text('Land preferences', style: KsnText.headlineSm),
        const SizedBox(height: 12),
        Text('Preferred province', style: KsnText.labelMd.variant),
        const SizedBox(height: 6),
        _chips(
          ['Negros Occidental', 'Negros Oriental'],
          (o) => _province == o,
          (o) => _province = o,
        ),
        const SizedBox(height: 12),
        Text('Target cities & towns', style: KsnText.labelMd.variant),
        const SizedBox(height: 6),
        _chips(
          [
            'Silay City',
            'Bacolod City',
            'Talisay',
            'Dumaguete',
            'Valencia',
            'Dauin',
          ],
          _cities.contains,
          (o) => _cities.contains(o) ? _cities.remove(o) : _cities.add(o),
        ),
        const SizedBox(height: 12),
        Text('Buying goal', style: KsnText.labelMd.variant),
        const SizedBox(height: 6),
        _chips(
          ['Residential', 'Agricultural', 'Commercial', 'Investment'],
          (o) => _goal == o,
          (o) => _goal = o,
        ),
        const SizedBox(height: 12),
        Text('Target budget range', style: KsnText.labelMd.variant),
        const SizedBox(height: 6),
        _chips(
          ['Under ₱1.5M', '₱1.5M – ₱5.0M', '₱5.0M – ₱10M', '₱10M+'],
          (o) => _budget == o,
          (o) => _budget = o,
        ),
        const SizedBox(height: 12),
        Text('Preferred payment terms', style: KsnText.labelMd.variant),
        const SizedBox(height: 6),
        _chips(
          ['Bank / Pag-IBIG', 'Spot Cash', 'In-house Installment'],
          (o) => _payment == o,
          (o) => _payment = o,
        ),
      ],
    ),
  );
}

// ───────────────────────── Settings & alerts ─────────────────────────

class SettingsAlertsScreen extends StatefulWidget {
  const SettingsAlertsScreen({super.key});
  @override
  State<SettingsAlertsScreen> createState() => _SettingsAlertsScreenState();
}

class _SettingsAlertsScreenState extends State<SettingsAlertsScreen> {
  bool _newLots = true, _price = true, _sms = true, _twoFa = false;

  Widget _switch(String title, String sub, bool v, ValueChanged<bool> on) =>
      SwitchListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        value: v,
        onChanged: (x) => setState(() => on(x)),
        activeThumbColor: KsnColors.onPrimary,
        activeTrackColor: KsnColors.primary,
        title: Text(title, style: KsnText.titleMd.copyWith(fontSize: 15)),
        subtitle: Text(sub, style: KsnText.labelMd.variant),
      );

  Widget _nav(String title, String? sub, VoidCallback onTap) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: KsnText.titleMd.copyWith(fontSize: 15)),
                if (sub != null) Text(sub, style: KsnText.labelMd.variant),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: KsnColors.onSurfaceVariant),
        ],
      ),
    ),
  );

  Widget _group(List<Widget> rows) => Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(KsnRadius.lg),
      border: Border.all(color: KsnColors.outlineVariant),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const KsnDivider(),
          rows[i],
        ],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => KsnPage(
    title: 'Settings & alerts',
    onBack: () => context.pop(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Notifications & alerts', style: KsnText.headlineSm),
        const SizedBox(height: 8),
        _group([
          _switch(
            'New lot alerts',
            'Instant push for Silay & Bacolod',
            _newLots,
            (v) => _newLots = v,
          ),
          _switch(
            'Price drop alerts',
            'Notify when a saved lot drops price',
            _price,
            (v) => _price = v,
          ),
          _switch(
            'Site visit SMS reminders',
            '24 hours & 2 hours before viewing',
            _sms,
            (v) => _sms = v,
          ),
        ]),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => context.push('/profile/edit'),
            child: Text(
              'Edit preferences',
              style: KsnText.labelMd.colored(KsnColors.primary),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text('Account & security', style: KsnText.headlineSm),
        const SizedBox(height: 8),
        _group([
          _nav(
            'Government ID verification',
            'Optional · Speeds up site visit check-ins',
            () => context.push('/profile/edit'),
          ),
          _switch(
            'Two-factor SMS login',
            'Send OTP to +63 917 555 0148',
            _twoFa,
            (v) => _twoFa = v,
          ),
        ]),
        const SizedBox(height: 24),
        Text('Support & trust', style: KsnText.headlineSm),
        const SizedBox(height: 8),
        _group([
          _nav(
            'Verify a PRC broker or agent',
            'Check accreditation before transacting',
            () => showKsnToast(context, 'Enter a PRC license number'),
          ),
          _nav(
            'Report a listing or issue',
            'Daily support · 8 AM – 6 PM PHT',
            () => showKsnToast(context, 'Support will reach out shortly'),
          ),
        ]),
        const SizedBox(height: 24),
        Center(
          child: TextButton(
            onPressed: () =>
                showKsnToast(context, 'Deactivation requires confirmation'),
            child: Text(
              'Deactivate buyer account',
              style: KsnText.labelLg.colored(KsnColors.error),
            ),
          ),
        ),
      ],
    ),
  );
}

// ───────────────────────── Site visits ─────────────────────────

class MySiteVisitsScreen extends StatefulWidget {
  const MySiteVisitsScreen({super.key});
  @override
  State<MySiteVisitsScreen> createState() => _MySiteVisitsScreenState();
}

class _MySiteVisitsScreenState extends State<MySiteVisitsScreen> {
  int _tab = 0;
  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _months = [
    '',
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  String _when(DateTime d, {bool day = true}) {
    final h = d.hour > 12 ? d.hour - 12 : d.hour;
    final ap = d.hour >= 12 ? 'PM' : 'AM';
    final t = '$h:${d.minute.toString().padLeft(2, '0')} $ap';
    return day
        ? '${_days[d.weekday - 1]}, ${_months[d.month]} ${d.day} · $t'
        : '${_months[d.month]} ${d.day} · $t';
  }

  @override
  Widget build(BuildContext context) {
    final upcoming = siteVisits
        .where((v) => v.status != RequestStatus.completed)
        .toList();
    final past = siteVisits
        .where((v) => v.status == RequestStatus.completed)
        .toList();
    final shown = _tab == 0 ? upcoming : past;
    return KsnPage(
      title: 'My site visits',
      onBack: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/buyer/profile');
        }
      },
      trailing: TextButton(
        onPressed: () => context.go('/buyer/saved'),
        child: Text(
          '+ New visit',
          style: KsnText.labelMd.colored(KsnColors.primary),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          KsnTabBarLite(
            tabs: ['Upcoming (${upcoming.length})', 'Past (${past.length})'],
            index: _tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
          const SizedBox(height: 16),
          if (_tab == 0) ...[
            KsnCard(
              color: KsnColors.primaryContainer.withValues(alpha: .4),
              borderColor: KsnColors.primaryContainer,
              child: Row(
                children: [
                  const Icon(
                    Icons.event_available_outlined,
                    color: KsnColors.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Next viewing in 7 days',
                          style: KsnText.titleMd.copyWith(fontSize: 15),
                        ),
                        Text(
                          'Wed, Dec 9 · 10:30 AM · Silay City',
                          style: KsnText.labelMd.variant,
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => showKsnToast(context, 'Added to calendar'),
                    child: Text(
                      'Add to cal',
                      style: KsnText.labelMd.colored(KsnColors.primary),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          for (final v in shown) ...[
            _visitCard(context, v),
            const SizedBox(height: 16),
          ],
          const SizedBox(height: 8),
          KsnButton(
            label: 'Browse more Negros lots',
            style: KsnButtonStyle.outlined,
            onPressed: () => context.go('/buyer/home'),
          ),
        ],
      ),
    );
  }

  Widget _visitCard(BuildContext context, SiteVisit v) {
    final lot = lotById(v.lotId);
    final agent = agentById(v.agentId);
    final done = v.status == RequestStatus.completed;
    final confirmed = v.status == RequestStatus.confirmed;
    return KsnCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    done
                        ? KsnPill.sand('Completed')
                        : confirmed
                        ? const KsnPill('Confirmed', icon: Icons.check_circle)
                        : KsnPill.sand('Pending'),
                    Text('#${v.id}', style: KsnText.labelSm.variant),
                  ],
                ),
                Text(
                  _when(v.scheduledAt, day: !done),
                  style: KsnText.labelMd.tabular,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          LotSummary(
            lot: lot,
            onTap: () => context.push('/property/${lot.id}'),
          ),
          const SizedBox(height: 8),
          Text(
            '${agent.name} · ${agent.agency}',
            style: KsnText.labelMd.variant,
          ),
          const SizedBox(height: 8),
          if (done)
            Row(
              children: [
                const Icon(
                  Icons.sticky_note_2_outlined,
                  size: 18,
                  color: KsnColors.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Note: Flat terrain, cemented barangay road frontage verified.',
                    style: KsnText.labelMd.variant,
                  ),
                ),
              ],
            )
          else ...[
            Row(
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  size: 18,
                  color: KsnColors.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Meet at: ${v.meetingPoint}',
                    style: KsnText.labelMd,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(
                  confirmed ? Icons.checklist : Icons.schedule,
                  size: 18,
                  color: KsnColors.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    confirmed
                        ? 'Bring 1 valid ID · Agent bringing TCT & Tax Dec copy'
                        : 'Awaiting agent confirmation (usually within 2 hrs)',
                    style: KsnText.labelMd.variant,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: KsnButton(
                  label: done ? 'View property' : 'Reschedule',
                  style: KsnButtonStyle.outlined,
                  height: 44,
                  onPressed: () => context.push(
                    done
                        ? '/property/${lot.id}'
                        : '/property/${lot.id}/schedule-visit',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: KsnButton(
                  label: done ? 'Send offer' : 'Message agent',
                  height: 44,
                  onPressed: () => context.push(
                    done ? '/property/${lot.id}/inquiry' : '/buyer/messages',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Inquiries & offers ─────────────────────────

class MyInquiriesScreen extends StatefulWidget {
  const MyInquiriesScreen({super.key});
  @override
  State<MyInquiriesScreen> createState() => _MyInquiriesScreenState();
}

class _MyInquiriesScreenState extends State<MyInquiriesScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final cards = <Widget>[
      if (_tab != 2)
        _card(
          lots[0],
          'Agent Replied',
          '2 hrs ago',
          'Latest reply',
          '"Yes, clean TCT is ready for viewing on Dec 9."',
          [
            ('Chat', '/buyer/messages'),
            ('Visit', '/property/silay-500/schedule-visit'),
            ('Reserve', '/property/silay-500/reserve'),
          ],
          replied: true,
        ),
      if (_tab != 1)
        _card(
          lots[2],
          'Offer Pending',
          'Yesterday',
          'Your offer (Spot Cash)',
          '₱3,350,000',
          [
            ('Message agent', '/buyer/messages'),
            ('Update offer', '/property/bago-2400/inquiry'),
          ],
          offer: true,
        ),
      if (_tab == 0)
        _card(lots[3], 'Sent', '3 days ago', null, 'Follow up in chat', [
          ('Follow up in chat', '/buyer/messages'),
        ], sent: true),
    ];
    return KsnPage(
      title: 'Inquiries & offers',
      subtitle: '3 active',
      onBack: () => context.pop(),
      child: Column(
        children: [
          KsnTabBarLite(
            tabs: const ['All (3)', 'Replied (1)', 'Offers (1)'],
            index: _tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
          const SizedBox(height: 16),
          for (final c in cards) ...[c, const SizedBox(height: 16)],
        ],
      ),
    );
  }

  Widget _card(
    LotListing l,
    String status,
    String when,
    String? label,
    String body,
    List<(String, String)> actions, {
    bool replied = false,
    bool offer = false,
    bool sent = false,
  }) {
    final a = agentById(l.agentId);
    return KsnCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              replied
                  ? KsnPill(status)
                  : offer
                  ? KsnPill.sand(status)
                  : KsnPill(
                      status,
                      bg: KsnColors.surfaceContainer,
                      fg: KsnColors.onSurfaceVariant,
                    ),
              const Spacer(),
              Text(when, style: KsnText.labelSm.variant),
            ],
          ),
          const SizedBox(height: 12),
          LotSummary(lot: l, onTap: () => context.push('/property/${l.id}')),
          const SizedBox(height: 8),
          Text('${a.name} · ${a.agency}', style: KsnText.labelMd.variant),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: KsnColors.surfaceLow,
              borderRadius: BorderRadius.circular(KsnRadius.md),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (label != null) Text(label, style: KsnText.labelSm.variant),
                Text(
                  body,
                  style: offer
                      ? KsnText.headlineSm.tabular.colored(KsnColors.primary)
                      : KsnText.bodyMd,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 0; i < actions.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: KsnButton(
                    label: actions[i].$1,
                    height: 44,
                    style: i == actions.length - 1 && !sent
                        ? KsnButtonStyle.primary
                        : KsnButtonStyle.outlined,
                    onPressed: () => context.push(actions[i].$2),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Reservations ─────────────────────────

class MyReservationsScreen extends StatefulWidget {
  const MyReservationsScreen({super.key});
  @override
  State<MyReservationsScreen> createState() => _MyReservationsScreenState();
}

class _MyReservationsScreenState extends State<MyReservationsScreen> {
  bool _idUploaded = false, _refund = false;

  Widget _step(IconData icon, Color c, String label, String status) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Icon(icon, size: 22, color: c),
        const SizedBox(width: 12),
        Expanded(child: Text(label, style: KsnText.bodyMd)),
        Text(status, style: KsnText.labelMd.colored(c)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final lot = lots[0];
    return KsnPage(
      title: 'My reservations',
      subtitle: '1 active hold',
      onBack: () => context.pop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          KsnCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    KsnPill(
                      _refund ? 'Refund queued' : '5 days left',
                      icon: Icons.timer_outlined,
                    ),
                    const Spacer(),
                    Text('Ref #KSN-RES-9042', style: KsnText.labelSm.variant),
                  ],
                ),
                const SizedBox(height: 12),
                LotSummary(
                  lot: lot,
                  onTap: () => context.push('/property/${lot.id}'),
                ),
                const SizedBox(height: 8),
                Text(
                  'Clarisse Santos · Silay Realty',
                  style: KsnText.labelMd.variant,
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: KsnDivider(),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '7-day refundable hold',
                          style: KsnText.labelSm.variant,
                        ),
                        Text('Expires Dec 9, 2026', style: KsnText.labelLg),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Deposit held via GCash',
                          style: KsnText.labelSm.variant,
                        ),
                        Text(
                          '₱20,000',
                          style: KsnText.headlineSm.tabular.colored(
                            KsnColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text('Verification checklist', style: KsnText.headlineSm),
          const SizedBox(height: 8),
          _step(
            Icons.check_circle,
            KsnColors.primary,
            'Reservation deposit confirmed',
            'Done',
          ),
          _step(
            Icons.pending_outlined,
            KsnColors.secondary,
            'Certified TCT copy review',
            'In review',
          ),
          _idUploaded
              ? _step(
                  Icons.check_circle,
                  KsnColors.primary,
                  'Buyer valid ID upload',
                  'Done',
                )
              : _step(
                  Icons.radio_button_unchecked,
                  KsnColors.outline,
                  'Buyer valid ID upload',
                  'Needed',
                ),
          const SizedBox(height: 12),
          KsnButton(
            label: _idUploaded ? 'Valid ID uploaded' : 'Upload Valid ID',
            icon: Icons.upload_file,
            onPressed: _idUploaded
                ? null
                : () => setState(() => _idUploaded = true),
          ),
          const SizedBox(height: 8),
          KsnButton(
            label: 'Message Agent',
            icon: Icons.chat_bubble_outline,
            style: KsnButtonStyle.outlined,
            onPressed: () => context.push('/buyer/messages'),
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: _refund ? null : () => setState(() => _refund = true),
              child: Text(
                'Cancel Hold & Request Refund',
                style: KsnText.labelLg.colored(KsnColors.error),
              ),
            ),
          ),
          if (_refund)
            KsnCard(
              color: KsnColors.secondaryContainer.withValues(alpha: .5),
              borderColor: KsnColors.warmSand,
              child: Text(
                'Refund request queued. ₱20,000 returns to your GCash within 24–48 hours.',
                style: KsnText.bodyMd,
              ),
            ),
          const SizedBox(height: 16),
          KsnCard(
            color: KsnColors.primaryContainer.withValues(alpha: .35),
            borderColor: KsnColors.primaryContainer,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.verified_user_outlined,
                  color: KsnColors.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '100% refundable during 7-day hold',
                        style: KsnText.titleMd.copyWith(fontSize: 15),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Your deposit is deducted from the downpayment when you sign, or refunded in full if title verification fails.',
                        style: KsnText.labelMd.variant,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Land buying guide ─────────────────────────

class BuyingGuideScreen extends StatefulWidget {
  const BuyingGuideScreen({super.key});
  @override
  State<BuyingGuideScreen> createState() => _BuyingGuideScreenState();
}

class _BuyingGuideScreenState extends State<BuyingGuideScreen> {
  final _checked = <int>{0};
  static const _steps = [
    (
      '1. Verify Certified True Copy (TCT / OCT)',
      'Confirm the title number at the Bacolod, Silay, or Dumaguete Registry of Deeds has no liens or mortgages.',
    ),
    (
      '2. Check Tax Declaration & RPT receipts',
      "Request the latest Tax Clearance from the City or Municipal Treasurer's Office to ensure zero unpaid taxes.",
    ),
    (
      '3. Confirm zoning & DAR clearance',
      'For former sugarcane or agricultural lots, verify DAR Conversion or Exemption Clearance before building.',
    ),
    (
      '4. Budget for closing taxes & transfer',
      'Clarify who pays Capital Gains Tax (6%, usually seller) vs. Doc Stamp (1.5%), Transfer Tax, and Registration Fee.',
    ),
  ];

  @override
  Widget build(BuildContext context) => KsnPage(
    title: 'Land buying guide',
    onBack: () => context.pop(),
    bottom: KsnButton(
      label: 'Ask a verified KSN agent',
      icon: Icons.support_agent,
      onPressed: () => context.go('/buyer/messages'),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        KsnCard(
          color: KsnColors.primary,
          borderColor: KsnColors.primary,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.verified_user_outlined, color: Colors.white),
              const SizedBox(height: 8),
              Text('Negros Due Diligence', style: KsnText.headlineSm.onPrimary),
              Text(
                '4 steps before you pay a reservation',
                style: KsnText.titleMd.colored(KsnColors.primaryContainer),
              ),
              const SizedBox(height: 8),
              Text(
                'Use this checklist during your site visit in Negros Occidental or Negros Oriental.',
                style: KsnText.bodyMd.colored(
                  Colors.white.withValues(alpha: .9),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Buyer checklist', style: KsnText.headlineSm),
            Text(
              '${_checked.length} of 4 checked',
              style: KsnText.labelMd.variant,
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < _steps.length; i++) ...[
          KsnCard(
            onTap: () => setState(
              () => _checked.contains(i) ? _checked.remove(i) : _checked.add(i),
            ),
            color: _checked.contains(i)
                ? KsnColors.primaryContainer.withValues(alpha: .3)
                : KsnColors.surface,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  _checked.contains(i)
                      ? Icons.check_box
                      : Icons.check_box_outline_blank,
                  color: KsnColors.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _steps[i].$1,
                        style: KsnText.titleMd.copyWith(fontSize: 15),
                      ),
                      const SizedBox(height: 4),
                      Text(_steps[i].$2, style: KsnText.labelMd.variant),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 12),
        Text(
          'Sample buyer closing costs (₱2.8M lot)',
          style: KsnText.headlineSm,
        ),
        const SizedBox(height: 12),
        KsnCard(
          color: KsnColors.surfaceLow,
          child: Column(
            children: [
              _cost('Documentary Stamp (1.5%)', '₱42,000'),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: KsnDivider(),
              ),
              _cost('Transfer Tax (~0.5%–0.75%)', '₱14,000 – ₱21,000'),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: KsnDivider(),
              ),
              _cost('Registry & Notarial', '~₱28,000'),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _cost(String k, String v) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Flexible(child: Text(k, style: KsnText.bodyMd.variant)),
      const SizedBox(width: 8),
      Text(v, style: KsnText.labelLg.tabular),
    ],
  );
}
