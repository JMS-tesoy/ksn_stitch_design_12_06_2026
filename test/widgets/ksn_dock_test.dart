import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ksn_stitch_design_12_06_2026/state/providers.dart';
import 'package:ksn_stitch_design_12_06_2026/theme/app_theme.dart';
import 'package:ksn_stitch_design_12_06_2026/widgets/ksn_dock.dart';

void main() {
  testWidgets('dock shows unread counts and caps large counts', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildKsnTheme(),
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: KsnFloatingDock(
              items: const [
                DockItem(Icons.chat_bubble_outline, 'Messages', badgeCount: 1),
                DockItem(Icons.chat, 'Selected', badgeCount: 7),
                DockItem(Icons.person_outline, 'Profile', badgeCount: 123),
                DockItem(Icons.home_outlined, 'Home'),
              ],
              selected: 1,
              onSelect: (_) {},
            ),
          ),
        ),
      ),
    );

    expect(find.text('1'), findsOneWidget);
    expect(find.text('99+'), findsOneWidget);
    expect(find.text('7'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('unread provider matches the sum of unread thread counts', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(unreadMessagesProvider), 1);
  });
}
