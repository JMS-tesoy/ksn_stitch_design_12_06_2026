import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../state/providers.dart';
import '../theme/app_theme.dart';

class DockItem {
  const DockItem(this.icon, this.label, {this.badgeCount = 0});
  final IconData icon;
  final String label;
  final int badgeCount;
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
                if (item.badgeCount > 0 && !active)
                  Positioned(
                    right: -8,
                    top: -8,
                    child: Container(
                      constraints: const BoxConstraints(
                        minWidth: 16,
                        minHeight: 16,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: KsnColors.error,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        item.badgeCount > 99 ? '99+' : '${item.badgeCount}',
                        style: KsnText.labelSm
                            .colored(Colors.white)
                            .copyWith(fontSize: 9, height: 1),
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

class BuyerShell extends ConsumerWidget {
  const BuyerShell({super.key, required this.navigationShell});
  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadMessagesProvider);
    final threadVisible = ref.watch(messageThreadVisibleProvider(false));
    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          Positioned.fill(child: navigationShell),
          if (navigationShell.currentIndex != 3 || !threadVisible)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SafeArea(
                top: false,
                child: KsnFloatingDock(
                  items: [
                    const DockItem(Icons.home_outlined, 'Home'),
                    const DockItem(Icons.map_outlined, 'Map'),
                    DockItem(
                      navigationShell.currentIndex == 2
                          ? Icons.favorite
                          : Icons.favorite_border,
                      'Saved',
                    ),
                    DockItem(
                      Icons.chat_bubble_outline,
                      'Messages',
                      badgeCount: unread,
                    ),
                    const DockItem(Icons.person_outline, 'Profile'),
                  ],
                  selected: navigationShell.currentIndex,
                  onSelect: (i) => navigationShell.goBranch(
                    i,
                    initialLocation: i == navigationShell.currentIndex,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Agent branches: 0 dashboard, 1 leads, 2 listings, 3 messages.
/// Dock: Dashboard · Post lot (opens flow) · Leads · Messages.
class AgentShell extends ConsumerWidget {
  const AgentShell({super.key, required this.navigationShell});
  final StatefulNavigationShell navigationShell;

  static const _branchForTab = [0, -1, 1, 3];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadMessagesProvider);
    final threadVisible = ref.watch(messageThreadVisibleProvider(true));
    final current = navigationShell.currentIndex;
    final selected = switch (current) {
      1 => 2,
      3 => 3,
      _ => 0,
    };
    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          Positioned.fill(child: navigationShell),
          if (current != 3 || !threadVisible)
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
                      badgeCount: unread,
                    ),
                  ],
                  selected: selected,
                  onSelect: (i) {
                    final b = _branchForTab[i];
                    if (b < 0) {
                      context.push('/agent/post-listing');
                    } else {
                      navigationShell.goBranch(
                        b,
                        initialLocation: b == current,
                      );
                    }
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}
