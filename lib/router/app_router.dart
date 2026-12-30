import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../auth/auth_controller.dart';
import '../auth/auth_landing.dart';
import '../config/supabase_config.dart';
import '../screens/agent/agent_analytics_screen.dart';
import '../screens/agent/agent_billing_screen.dart';
import '../screens/agent/agent_cobroke_screen.dart';
import '../screens/agent/agent_flyer_screen.dart';
import '../screens/agent/agent_handover_screen.dart';
import '../screens/agent/agent_boost_screen.dart';
import '../screens/agent/agent_inbox_screen.dart';
import '../screens/agent/agent_leads_screen.dart';
import '../screens/agent/agent_offers_screen.dart';
import '../screens/agent/agent_profile_screen.dart';
import '../screens/agent/agent_reservations_screen.dart';
import '../screens/agent/agent_screens.dart';
import '../screens/agent/agent_verification_screen.dart';
import '../screens/agent/agent_visits_screen.dart';
import '../screens/agent/listing_editor_screens.dart';
import '../screens/auth/auth_screens.dart';
import '../screens/auth/email_auth_screens.dart';
import '../screens/buyer/account_security.dart';
import '../screens/buyer/agent_application_screen.dart';
import '../screens/buyer/buyer_account.dart';
import '../screens/buyer/buyer_discovery.dart';
import '../screens/buyer/handover_packet_screen.dart';
import '../screens/buyer/offers_screens.dart';
import '../screens/buyer/reservation_screens.dart';
import '../screens/buyer/workspace/workspace_affordability_screen.dart';
import '../screens/buyer/workspace/workspace_board_screen.dart';
import '../screens/buyer/workspace/workspace_checklist_screen.dart';
import '../screens/buyer/workspace/workspace_compare_screen.dart';
import '../screens/buyer/workspace/workspace_evaluation_details_screen.dart';
import '../screens/buyer/workspace/workspace_evaluation_form_screen.dart';
import '../screens/buyer/workspace/workspace_evaluations_screen.dart';
import '../screens/buyer/workspace/workspace_hub_screen.dart';
import '../screens/buyer/workspace/workspace_location_screen.dart';
import '../screens/buyer/workspace/workspace_next_steps_screen.dart';
import '../screens/buyer/workspace/workspace_preferences_screen.dart';
import '../screens/buyer/workspace/workspace_questions_screen.dart';
import '../screens/buyer/workspace/workspace_routes.dart';
import '../screens/buyer/workspace/workspace_visit_notes_screen.dart';
import '../screens/property/property_screens.dart';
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

class _RouterRefresh extends ChangeNotifier {
  void ping() => notifyListeners();
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh();
  ref.onDispose(refresh.dispose);
  ref.listen<AuthState>(authProvider, (_, _) => refresh.ping());
  return createAppRouter(
    () => ref.read(authProvider),
    refreshListenable: refresh,
    onLinkNoticeHandled: () =>
        ref.read(authProvider.notifier).clearLinkNotice(),
  );
});

bool _isProtectedPath(String path) =>
    path.startsWith('/agent') ||
    path == '/messages' ||
    path.startsWith('/profile/') ||
    path == '/buyer/inquiries' ||
    path.startsWith('/buyer/offers') ||
    path.startsWith('/buyer/reservations') ||
    path.startsWith('/buyer/workspace') ||
    path == '/reservation-confirmed' ||
    path == '/become-agent' ||
    path == '/booking-confirmation' ||
    path == kCompleteProfileRoute;

bool _isGuestOnlyAuthPath(String path) =>
    path == '/auth' ||
    path == '/auth/verify-email' ||
    path == '/auth/resend-email' ||
    path == '/auth/forgot-password' ||
    path == '/auth/reset-password' ||
    path == '/auth/password-updated';

String? _safeRedirect(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  final uri = Uri.tryParse(raw);
  if (uri == null || uri.hasScheme || uri.hasAuthority) return null;
  if (!uri.path.startsWith('/')) return null;
  if (uri.path == '/splash' || uri.path.startsWith('/auth')) return null;
  return uri.toString();
}

String _noticeTarget(AuthLinkNotice notice) {
  switch (notice.landing) {
    case AuthLanding.recovery:
      return Uri(
        path: '/auth/forgot-password',
        queryParameters: {'notice': 'link-expired'},
      ).toString();
    case AuthLanding.confirm:
      return Uri(
        path: '/auth/verify-email',
        queryParameters: {'notice': 'link-expired'},
      ).toString();
    case null:
      return Uri(
        path: '/auth',
        queryParameters: {'mode': 'login', 'notice': 'link-expired'},
      ).toString();
  }
}

GoRouter createAppRouter(
  AuthState Function() readAuth, {
  String initialLocation = '/splash',
  Listenable? refreshListenable,
  void Function()? onLinkNoticeHandled,
}) => GoRouter(
  navigatorKey: GlobalKey<NavigatorState>(debugLabel: 'root'),
  initialLocation: initialLocation,
  refreshListenable: refreshListenable,
  redirect: (c, s) {
    final auth = readAuth();
    final uri = s.uri;
    final path = uri.path;

    // A custom-scheme callback URL is consumed by Supabase auth handling; it
    // should never render as an app route.
    if (uri.scheme == SupabaseConfig.appScheme) return '/splash';

    // Legacy URLs from before chat became one pushed route and auth one screen.
    if (path == '/auth/login') {
      final params = Map<String, String>.from(uri.queryParameters)
        ..['mode'] = 'login';
      return Uri(path: '/auth', queryParameters: params).toString();
    }
    if (path == '/buyer/messages') {
      return uri.hasQuery
          ? Uri(
              path: '/messages',
              queryParameters: uri.queryParametersAll,
            ).toString()
          : '/messages';
    }
    if (path == '/agent/messages' ||
        (path == '/messages' && auth.isAgentMode)) {
      final target = auth.isAgentMode ? '/agent/inbox' : '/messages';
      return uri.hasQuery
          ? Uri(
              path: target,
              queryParameters: uri.queryParametersAll,
            ).toString()
          : target;
    }
    if (path == '/compare') return '/compare-lots';

    final notice = auth.linkNotice;
    if (notice != null) {
      final target = _noticeTarget(notice);
      // Clearing auth state synchronously here would modify a provider while
      // the router is building. Defer it and keep the redirect idempotent.
      if (onLinkNoticeHandled != null) {
        scheduleMicrotask(onLinkNoticeHandled);
      }
      if (!auth.isSignedIn) {
        return uri.toString() == target ? null : target;
      }
    }

    if (auth.isRecovery) {
      if (path != '/auth/reset-password') return '/auth/reset-password';
      return null;
    }

    if (auth.isSignedIn && auth.landing == AuthLanding.confirm) {
      if (path != '/auth/account-verified') return '/auth/account-verified';
      return null;
    }

    if (auth.isSignedIn && auth.pendingProfileSetup) {
      if (path != kCompleteProfileRoute) {
        final redirect = _safeRedirect(uri.queryParameters['redirect']);
        return redirect == null
            ? kCompleteProfileRoute
            : Uri(
                path: kCompleteProfileRoute,
                queryParameters: {'redirect': redirect},
              ).toString();
      }
      return null;
    }

    if (auth.isSignedIn && _isGuestOnlyAuthPath(path)) {
      return _safeRedirect(uri.queryParameters['redirect']) ??
          homeFor(auth.role);
    }

    if (!auth.isSignedIn && _isProtectedPath(path)) {
      return Uri(
        path: '/auth',
        queryParameters: {'mode': 'login', 'redirect': uri.toString()},
      ).toString();
    }

    // Area guards: persona comes from the session, never from the URL.
    final agentMode = auth.isAgentMode;
    if (path == '/become-agent' && auth.isActiveAgent) {
      return auth.isAgentMode ? kAgentHome : kBuyerHome;
    }
    if (path.startsWith('/agent') && !agentMode) return kBuyerHome;
    if ((path.startsWith('/buyer') ||
            (path.startsWith('/profile/') && path != '/profile/security')) &&
        agentMode) {
      return kAgentHome;
    }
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
        redirect: s.uri.queryParameters['redirect'],
        notice: s.uri.queryParameters['notice'],
      ),
    ),
    _r(
      '/auth/verify-email',
      (c, s) => VerifyEmailScreen(
        initialEmail: s.uri.queryParameters['email'] ?? '',
        notice: s.uri.queryParameters['notice'],
      ),
    ),
    _r(
      '/auth/resend-email',
      (c, s) =>
          ResendEmailScreen(initialEmail: s.uri.queryParameters['email'] ?? ''),
    ),
    _r('/auth/account-verified', (c, s) => const AccountVerifiedScreen()),
    _r(
      kCompleteProfileRoute,
      (c, s) =>
          CompleteProfileScreen(redirect: s.uri.queryParameters['redirect']),
    ),
    _r(
      '/auth/forgot-password',
      (c, s) => ForgotPasswordScreen(notice: s.uri.queryParameters['notice']),
    ),
    _r('/auth/reset-password', (c, s) => const ResetPasswordScreen()),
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
        body: MessagesScreen(
          isAgent: readAuth().isAgentMode,
          initialThreadId: s.uri.queryParameters['thread'],
        ),
      ),
    ),

    _r('/search', (c, s) => const SearchScreen()),
    _overlay('/filter-sheet', const FilterSheetScreen()),
    _r('/results', (c, s) => const ResultsListScreen()),
    _r('/notifications', (c, s) => const NotificationsScreen()),
    _r('/buying-guide', (c, s) => const BuyingGuideScreen()),
    _r(
      '/loan-calculator',
      (c, s) => LoanCalculatorScreen(lotId: s.uri.queryParameters['lot']),
    ),
    _overlay('/map-filter-overlay', const MapFilterOverlayScreen()),
    _r('/compare-lots', (c, s) => const CompareLotsScreen()),
    _r('/profile/edit', (c, s) => const EditProfileScreen()),
    _r('/profile/settings', (c, s) => const SettingsAlertsScreen()),
    _r('/profile/security', (c, s) => const AccountSecurityScreen()),
    _r('/profile/visits', (c, s) => const MySiteVisitsScreen()),
    _r('/become-agent', (c, s) => const AgentApplicationScreen()),
    _r('/buyer/inquiries', (c, s) => const MyInquiriesScreen()),
    _r('/buyer/offers', (c, s) => const MyOffersScreen()),
    _r(
      '/buyer/offers/:reference',
      (c, s) => OfferDetailScreen(reference: s.pathParameters['reference']!),
    ),
    _r('/buyer/reservations', (c, s) => const MyReservationsScreen()),
    _r(
      '/buyer/reservations/:reference/handover',
      (c, s) => HandoverPacketScreen(reference: s.pathParameters['reference']!),
    ),
    _r(
      '/buyer/reservations/:reference',
      (c, s) =>
          ReservationDetailScreen(reference: s.pathParameters['reference']!),
    ),
    _r(
      '/reservation-confirmed',
      (c, s) =>
          ReservationConfirmedScreen(reference: s.uri.queryParameters['ref']),
    ),

    _r(kWorkspaceRoot, (c, s) => const WorkspaceHubScreen()),
    _r(kWorkspaceEvaluations, (c, s) => const WorkspaceEvaluationsScreen()),
    _r(
      kWorkspaceEvaluate,
      (c, s) => WorkspaceEvaluationFormScreen(
        listingId: s.uri.queryParameters['listing'],
      ),
    ),
    _r(
      '$kWorkspaceEvaluations/:id',
      (c, s) => WorkspaceEvaluationDetailsScreen(
        evaluationId: s.pathParameters['id']!,
      ),
    ),
    _r(
      '$kWorkspaceEvaluations/:id/edit',
      (c, s) =>
          WorkspaceEvaluationFormScreen(evaluationId: s.pathParameters['id']!),
    ),
    _r(kWorkspaceBoard, (c, s) => const WorkspaceBoardScreen()),
    _r(kWorkspaceCompare, (c, s) => const WorkspaceCompareScreen()),
    _r(
      kWorkspaceChecklist,
      (c, s) =>
          WorkspaceChecklistScreen(listingId: s.uri.queryParameters['listing']),
    ),
    _r(
      kWorkspaceVisitNotes,
      (c, s) => WorkspaceVisitNotesScreen(
        listingId: s.uri.queryParameters['listing'],
      ),
    ),
    _r(
      kWorkspaceAffordability,
      (c, s) => WorkspaceAffordabilityScreen(
        listingId: s.uri.queryParameters['listing'],
      ),
    ),
    _r(
      kWorkspacePreferences,
      (c, s) => WorkspacePreferencesScreen(
        listingId: s.uri.queryParameters['listing'],
      ),
    ),
    _r(
      kWorkspaceQuestions,
      (c, s) =>
          WorkspaceQuestionsScreen(listingId: s.uri.queryParameters['listing']),
    ),
    _r(
      kWorkspaceLocation,
      (c, s) =>
          WorkspaceLocationScreen(listingId: s.uri.queryParameters['listing']),
    ),
    _r(kWorkspaceNextSteps, (c, s) => const WorkspaceNextStepsScreen()),

    _r(
      '/property/:id',
      (c, s) => PropertyDetailsScreen(lotId: _lot(s)),
      routes: [
        _r('gallery', (c, s) => PhotoGalleryScreen(lotId: _lot(s))),
        _r('inquiry', (c, s) => SendInquiryScreen(lotId: _lot(s))),
        _r('schedule-visit', (c, s) => ScheduleVisitScreen(lotId: _lot(s))),
        _r('offer', (c, s) => MakeOfferScreen(lotId: _lot(s))),
        _r('reserve', (c, s) => ReserveCheckoutScreen(lotId: _lot(s))),
      ],
    ),
    _r('/booking-confirmation', (c, s) {
      return BookingConfirmationScreen(reference: s.uri.queryParameters['ref']);
    }),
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
    _r(
      '/agent/post-listing',
      (c, s) => ListingEditorScreen(listingId: s.uri.queryParameters['id']),
    ),
    GoRoute(
      path: '/agent/listing-published',
      pageBuilder: (c, s) => KsnOverlayPage(
        key: s.pageKey,
        child: ListingPublishedScreen(lotId: s.uri.queryParameters['lot']),
      ),
    ),
    _r(
      '/agent/boost-listing',
      (c, s) => BoostListingScreen(lotId: s.uri.queryParameters['lot'] ?? ''),
    ),
    _r('/agent/co-broke', (c, s) => const AgentCobrokeScreen()),
    _r(
      '/agent/flyer',
      (c, s) =>
          AgentFlyerScreen(lotId: s.uri.queryParameters['lot'] ?? ''),
    ),
    _r(
      '/agent/analytics',
      (c, s) =>
          AgentAnalyticsScreen(listingId: s.uri.queryParameters['lot'] ?? ''),
    ),
    _r(
      '/agent/inbox',
      (c, s) =>
          AgentInboxScreen(initialThreadId: s.uri.queryParameters['thread']),
    ),
    _r('/agent/verification', (c, s) => const AgentVerificationScreen()),
    _r('/agent/visits', (c, s) => const AgentVisitsScreen()),
    _r('/agent/offers', (c, s) => const AgentOffersScreen()),
    _r('/agent/reservations', (c, s) => const AgentReservationsScreen()),
    _r(
      '/agent/reservations/:reference/handover',
      (c, s) => AgentHandoverScreen(
        reference: s.pathParameters['reference']!,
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
            Text('The link may be out of date.', style: KsnText.bodyMd.variant),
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
