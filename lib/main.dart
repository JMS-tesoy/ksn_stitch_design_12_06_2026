import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router/app_router.dart';
import 'theme/app_theme.dart';

void main() => runApp(const ProviderScope(child: KsnApp()));

class KsnApp extends StatelessWidget {
  const KsnApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp.router(
        title: 'Kogihan Sa Negros',
        debugShowCheckedModeBanner: false,
        theme: buildKsnTheme(),
        routerConfig: appRouter,
      );
}
