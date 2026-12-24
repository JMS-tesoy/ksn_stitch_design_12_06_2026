import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth/auth_landing.dart';
import 'config/supabase_config.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (SupabaseConfig.isConfigured) {
    try {
      await Supabase.initialize(
        url: SupabaseConfig.trimmedUrl,
        publishableKey: SupabaseConfig.trimmedAnonKey,
        authOptions: FlutterAuthClientOptions(
          authFlowType: AuthFlowType.pkce,
          detectSessionInUri: true,
          detectSessionInUriPredicate: authDeepLinkPredicate,
        ),
      );
    } catch (error) {
      debugPrint('Supabase initialization failed: $error');
    }
  } else {
    debugPrint(
      'Supabase backend not configured: '
      '${SupabaseConfig.configurationError ?? 'unknown error'} '
      '${SupabaseConfig.setupHint}',
    );
  }
  runApp(const ProviderScope(child: KsnApp()));
}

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
