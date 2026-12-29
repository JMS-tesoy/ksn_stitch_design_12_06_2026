import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../state/messages_providers.dart';
import '../theme/app_theme.dart';
import 'ksn_compare.dart';
import 'ksn_widgets.dart';

class DockItem {
  const DockItem(this.icon, this.label, {this.badge = false});
  final IconData icon;
  final String label;
  final bool badge;
}

/// Floating bottom navigation dock (5 tabs Buyer / 4 tabs Agent).
class KsnFloatingDock extends StatelessWidget {
  const KsnFloatingDock({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelect,
  });
  final List<DockItem> items;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
    child: Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: KsnColors.surface,
        borderRadius: BorderRadius.circular(KsnRadius.xl),
        border: Border.all(color: KsnColors.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .12),
            blurRadius: 15,
            offset: const Offset(0, 10),
            spreadRadius: -3,
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: .08),
            blurRadius: 6,
            offset: const Offset(0, 4),
            spreadRadius: -4,
          ),
        ],
      ),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(child: _tab(items[i], i == selected, () => onSelect(i))),
        ],
      ),
    ),
  );

  Widget _tab(DockItem item, bool active, VoidCallback onTap) {
    final color = active ? KsnColors.onPrimary : KsnColors.onSurfaceVariant;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: KsnMotion.state,
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: active ? KsnColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(KsnRadius.md),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(item.icon, size: 20, color: color),
                if (item.badge && !active)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: KsnColors.error,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              item.label,
              style: KsnText.labelSm.colored(color),
              maxLines: 1,
            ),
          ],
        ),
      ),
    );
  }
}

/// Branches: 0 home, 1 map, 2 saved, 3 profile. Chat is a pushed route, so the
/// dock keeps all five tabs without a branch that hides the dock.
class BuyerShell extends ConsumerWidget {
  const BuyerShell({super.key, required this.navigationShell});
  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadMessagesProvider) > 0;
    final branch = navigationShell.currentIndex;
    return Scaffold(
      extendBody: true,
      body: KsnDockScope(
        child: Stack(
          children: [
            Positioned.fill(child: navigationShell),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CompareTray(),
                    KsnFloatingDock(
                      items: [
                        const DockItem(Icons.home_outlined, 'Home'),
                        const DockItem(Icons.map_outlined, 'Map'),
                        const DockItem(Icons.favorite_border, 'Saved'),
                        DockItem(
                          Icons.chat_bubble_outline,
                          'Messages',
                          badge: unread,
                        ),
                        const DockItem(Icons.person_outline, 'Profile'),
                      ],
                      selected: branch == 3 ? 4 : branch,
                      onSelect: (i) {
                        if (i == 3) {
                          context.push('/messages');
                          return;
                        }
                        final b = i == 4 ? 3 : i;
                        navigationShell.goBranch(
                          b,
                          initialLocation: b == branch,
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Agent branches: 0 dashboard, 1 leads, 2 listings.
/// Dock: Dashboard · Post lot (opens flow) · Leads · Messages.
class AgentShell extends ConsumerWidget {
  const AgentShell({super.key, required this.navigationShell});
  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadMessagesProvider) > 0;
    final branch = navigationShell.currentIndex;
    return Scaffold(
      extendBody: true,
      body: KsnDockScope(
        child: Stack(
          children: [
            Positioned.fill(child: navigationShell),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SafeArea(
                top: false,
                child: KsnFloatingDock(
                  items: [
                    const DockItem(Icons.dashboard_outlined, 'Dashboard'),
                    const DockItem(Icons.add_circle_outline, 'Post lot'),
                    const DockItem(Icons.group_outlined, 'Leads'),
                    DockItem(
                      Icons.chat_bubble_outline,
                      'Messages',
                      badge: unread,
                    ),
                  ],
                  // Leads maps to dock index 2; listings has no tab of its own,
                  // so -1 leaves the dock unhighlighted there instead of
                  // wrongly lighting up Dashboard.
                  selected: branch == 1 ? 2 : branch == 0 ? 0 : -1,
                  onSelect: (i) {
                    if (i == 1) {
                      context.push('/agent/post-listing');
                    } else if (i == 3) {
                      context.push('/messages');
                    } else if (i == 2) {
                      navigationShell.goBranch(1, initialLocation: branch == 1);
                    } else {
                      navigationShell.goBranch(0, initialLocation: branch == 0);
                    }
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
