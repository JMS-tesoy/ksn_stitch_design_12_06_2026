import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../models/models.dart';
import '../screens/agent/agent_screens.dart';
import '../screens/auth/auth_screens.dart';
import '../screens/buyer/buyer_account.dart';
import '../screens/buyer/buyer_discovery.dart';
import '../screens/property/property_screens.dart';
import '../state/providers.dart';
import '../theme/app_theme.dart';
import '../widgets/ksn_dock.dart';
import '../widgets/ksn_overlay.dart';
import '../widgets/ksn_widgets.dart';
import 'navigation.dart';

/// Full-screen push. Every route is built through this so a push uses the
/// design's 250ms fade + rise instead of Material's 300ms platform zoom.
GoRoute _r(
  String path,
  Widget Function(BuildContext, GoRouterState) b, {
  List<RouteBase> routes = const [],
}) => GoRoute(
  path: path,
  pageBuilder: (c, s) => CustomTransitionPage(
    key: s.pageKey,
    child: b(c, s),
    transitionDuration: KsnMotion.surface,
    reverseTransitionDuration: KsnMotion.surface,
    transitionsBuilder: ksnSurfaceTransition,
  ),
  routes: routes,
);

GoRoute _overlay(String path, Widget child) => GoRoute(
  path: path,
  pageBuilder: (c, s) => KsnOverlayPage(key: s.pageKey, child: child),
);

String _lot(GoRouterState s) => s.pathParameters['id']!;

final appRouterProvider = Provider<GoRouter>(
  (ref) => createAppRouter(() => ref.read(roleProvider)),
);

GoRouter createAppRouter(
  UserRole Function() readRole, {
  String initialLocation = '/splash',
}) => GoRouter(
  navigatorKey: GlobalKey<NavigatorState>(debugLabel: 'root'),
  initialLocation: initialLocation,
  redirect: (c, s) {
    final path = s.uri.path;
    // Legacy URLs from before chat became one pushed route and auth one screen.
    if (path == '/auth/login') return '/auth?mode=login';
    if (path == '/buyer/messages' || path == '/agent/messages') {
      return '/messages';
    }
    // Area guards: role comes from the session, never from the URL.
    final agent = readRole() == UserRole.agent;
    if (path.startsWith('/agent') && !agent) return kBuyerHome;
    if (path.startsWith('/buyer') && agent) return kAgentHome;
    return null;
  },
  errorBuilder: (c, s) => const _NotFoundScreen(),
  routes: [
    _r('/splash', (c, s) => const SplashScreen()),
    _r('/onboarding/browse', (c, s) => const OnboardingScreen(mapStep: false)),
    _r('/onboarding/map', (c, s) => const OnboardingScreen(mapStep: true)),
    _r(
      '/auth',
      (c, s) => AuthScreen(
        initialLogin: s.uri.queryParameters['mode'] == 'login',
      ),
    ),
    _overlay('/auth/google-picker', const GooglePickerScreen()),
    _r('/auth/verify-email', (c, s) => const VerifyEmailScreen()),
    _overlay('/auth/resend-email', const ResendEmailScreen()),
    _r('/auth/account-verified', (c, s) => const AccountVerifiedScreen()),
    _r('/auth/forgot-password', (c, s) => const ForgotPasswordScreen()),
    _r('/auth/reset-otp', (c, s) => const ResetOtpScreen()),
    _overlay('/auth/password-updated', const PasswordUpdatedScreen()),

    StatefulShellRoute.indexedStack(
      builder: (c, s, shell) => BuyerShell(navigationShell: shell),
      branches: [
        StatefulShellBranch(
          routes: [_r('/buyer/home', (c, s) => const HomeScreen())],
        ),
        StatefulShellBranch(
          routes: [_r('/buyer/map', (c, s) => const MapViewScreen())],
        ),
        StatefulShellBranch(
          routes: [_r('/buyer/saved', (c, s) => const SavedLotsScreen())],
        ),
        StatefulShellBranch(
          routes: [_r('/buyer/profile', (c, s) => const ProfileScreen())],
        ),
      ],
    ),

    // Chat is a pushed full-screen route, not a shell branch: it carries no
    // dock, and pushing keeps the listing or lead the user came from on the
    // stack so back returns there instead of resetting to Home. The screen
    // renders no Scaffold of its own (it used to sit inside a shell), so this
    // route supplies the Material ancestor its InkWells need.
    _r(
      '/messages',
      (c, s) => Scaffold(
        backgroundColor: KsnColors.surface,
        body: MessagesScreen(isAgent: readRole() == UserRole.agent),
      ),
    ),

    _r('/search', (c, s) => const SearchScreen()),
    _overlay('/filter-sheet', const FilterSheetScreen()),
    _r('/results', (c, s) => const ResultsListScreen()),
    _r('/notifications', (c, s) => const NotificationsScreen()),
    _r('/buying-guide', (c, s) => const BuyingGuideScreen()),
    _r(
      '/loan-calculator',
      (c, s) => LoanCalculatorScreen(
        lotId: s.uri.queryParameters['lot'] ?? 'silay-500',
      ),
    ),
    _overlay('/map-filter-overlay', const MapFilterOverlayScreen()),
    _r('/compare-lots', (c, s) => const CompareLotsScreen()),
    _r('/profile/edit', (c, s) => const EditProfileScreen()),
    _r('/profile/settings', (c, s) => const SettingsAlertsScreen()),
    _r('/profile/visits', (c, s) => const MySiteVisitsScreen()),
    _r('/buyer/inquiries', (c, s) => const MyInquiriesScreen()),
    _r('/buyer/reservations', (c, s) => const MyReservationsScreen()),

    _r(
      '/property/:id',
      (c, s) => PropertyDetailsScreen(lotId: _lot(s)),
      routes: [
        _r('gallery', (c, s) => PhotoGalleryScreen(lotId: _lot(s))),
        _r('inquiry', (c, s) => SendInquiryScreen(lotId: _lot(s))),
        _r('schedule-visit', (c, s) => ScheduleVisitScreen(lotId: _lot(s))),
        _r('reserve', (c, s) => ReserveCheckoutScreen(lotId: _lot(s))),
      ],
    ),
    _r('/booking-confirmation', (c, s) {
      final q = s.uri.queryParameters;
      return BookingConfirmationScreen(
        lotId: q['lot'] ?? 'silay-500',
        date: q['date'] ?? '2026-12-9',
        time: q['time'] ?? '10:30 AM',
      );
    }),
    _r(
      '/reservation-confirmed',
      (c, s) => ReservationConfirmedScreen(
        lotId: s.uri.queryParameters['lot'] ?? 'silay-500',
      ),
    ),

    StatefulShellRoute.indexedStack(
      builder: (c, s, shell) => AgentShell(navigationShell: shell),
      branches: [
        StatefulShellBranch(
          routes: [
            _r('/agent/dashboard', (c, s) => const AgentDashboardScreen()),
          ],
        ),
        StatefulShellBranch(
          routes: [_r('/agent/leads', (c, s) => const AgentLeadsScreen())],
        ),
        StatefulShellBranch(
          routes: [
            _r('/agent/listings', (c, s) => const ManageListingsScreen()),
          ],
        ),
      ],
    ),
    _r('/agent/post-listing', (c, s) => const PostListingDetailsScreen()),
    _r('/agent/post-listing/media', (c, s) => const PostListingMediaScreen()),
    _overlay(
      '/agent/listing-published',
      const KsnOverlay(child: ListingPublishedScreen()),
    ),
    _r(
      '/agent/boost-listing',
      (c, s) => BoostListingScreen(
        lotId: s.uri.queryParameters['lot'] ?? 'silay-500',
      ),
    ),
    _r('/agent/profile', (c, s) => const AgentProfileScreen()),
    _r('/agent/billing', (c, s) => const AgentBillingScreen()),
  ],
);

/// Themed fallback for unmatched locations, so a bad deep link does not land on
/// go_router's raw error page. The unmatched URI is deliberately not echoed:
/// it is attacker-controlled input and may carry tokens in its query/fragment.
class _NotFoundScreen extends StatelessWidget {
  const _NotFoundScreen();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: KsnSpace.pageH),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Spacer(),
            const Icon(
              Icons.explore_off_outlined,
              size: 40,
              color: KsnColors.outline,
            ),
            const SizedBox(height: KsnSpace.lg),
            Text('We could not find that page', style: KsnText.headlineSm),
            const SizedBox(height: KsnSpace.sm),
            Text(
              'The link may be out of date.',
              style: KsnText.bodyMd.variant,
            ),
            const SizedBox(height: KsnSpace.x2),
            KsnButton(
              label: 'Back to home',
              onPressed: () => context.go(homeFor(roleOf(context))),
            ),
            const Spacer(flex: 2),
          ],
        ),
      ),
    ),
  );
}
