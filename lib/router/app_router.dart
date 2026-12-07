import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../screens/agent/agent_screens.dart';
import '../screens/auth/auth_screens.dart';
import '../screens/buyer/buyer_account.dart';
import '../screens/buyer/buyer_discovery.dart';
import '../screens/property/property_screens.dart';
import '../widgets/ksn_dock.dart';
import '../widgets/ksn_overlay.dart';

final _rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');

GoRoute _r(String path, Widget Function(BuildContext, GoRouterState) b) =>
    GoRoute(path: path, builder: b);

GoRoute _auth(String path, bool login) => GoRoute(
  path: path,
  pageBuilder: (context, state) => NoTransitionPage<void>(
    key: state.pageKey,
    child: AuthScreen(login: login),
  ),
);

GoRoute _overlay(String path, Widget child) => GoRoute(
  path: path,
  pageBuilder: (c, s) => KsnOverlayPage(key: s.pageKey, child: child),
);

String _lot(GoRouterState s) => s.pathParameters['id']!;

final GoRouter appRouter = GoRouter(
  navigatorKey: _rootKey,
  initialLocation: '/splash',
  routes: [
    _r('/splash', (c, s) => const SplashScreen()),
    _r('/onboarding/browse', (c, s) => const OnboardingScreen(mapStep: false)),
    _r('/onboarding/map', (c, s) => const OnboardingScreen(mapStep: true)),
    _auth('/auth', false),
    _auth('/auth/login', true),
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
          routes: [_r('/buyer/messages', (c, s) => const MessagesScreen())],
        ),
        StatefulShellBranch(
          routes: [_r('/buyer/profile', (c, s) => const ProfileScreen())],
        ),
      ],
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

    GoRoute(
      path: '/property/:id',
      builder: (c, s) => PropertyDetailsScreen(lotId: _lot(s)),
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
        StatefulShellBranch(
          routes: [
            _r(
              '/agent/messages',
              (c, s) => const MessagesScreen(isAgent: true),
            ),
          ],
        ),
      ],
    ),
    _r('/agent/post-listing', (c, s) => const PostListingDetailsScreen()),
    _r('/agent/post-listing/media', (c, s) => const PostListingMediaScreen()),
    _r('/agent/listings/:id/edit', (c, s) => EditListingScreen(lotId: _lot(s))),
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
