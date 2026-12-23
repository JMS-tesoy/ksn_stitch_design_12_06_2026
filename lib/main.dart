import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router/app_router.dart';
import 'theme/app_theme.dart';

void main() => runApp(const ProviderScope(child: KsnApp()));

class KsnApp extends ConsumerWidget {
  const KsnApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
        title: 'Kogihan Sa Negros',
        debugShowCheckedModeBanner: false,
        theme: buildKsnTheme(),
        // The design system is one light palette; pin it so a dark-mode device
        // cannot hand a different brightness to the widget tree.
        themeMode: ThemeMode.light,
        routerConfig: ref.watch(appRouterProvider),
      );
}
