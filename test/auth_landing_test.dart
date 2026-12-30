import 'package:flutter_test/flutter_test.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_landing.dart';

void main() {
  setUp(() => AuthLandingTracker.instance.resetForTest());
  tearDown(() => AuthLandingTracker.instance.resetForTest());

  group('auth deep links', () {
    test('custom confirm and recovery links become pending landings', () {
      final tracker = AuthLandingTracker.instance;
      expect(
        tracker.handleDeepLink(
          Uri.parse('ksnpropertyfinder://auth-callback/confirm?code=abc'),
        ),
        isTrue,
      );
      expect(tracker.consumeLanding(), AuthLanding.confirm);
      expect(tracker.consumeLanding(), isNull);

      expect(
        tracker.handleDeepLink(
          Uri.parse('ksnpropertyfinder://auth-callback/recovery?code=abc'),
        ),
        isTrue,
      );
      expect(tracker.consumeLanding(), AuthLanding.recovery);
    });

    test('custom links with auth errors emit an expired notice immediately', () {
      final tracker = AuthLandingTracker.instance;
      expect(
        tracker.handleDeepLink(
          Uri.parse(
            'ksnpropertyfinder://auth-callback/recovery?error=access_denied&error_description=expired',
          ),
        ),
        isTrue,
      );
      expect(tracker.pending, isNull);
      final notices = tracker.takePendingNotices();
      expect(notices.length, 1);
      expect(notices.single.landing, AuthLanding.recovery);
      expect(notices.single.expired, isTrue);
    });

    test('generic auth-param errors have no landing target', () {
      final tracker = AuthLandingTracker.instance;
      expect(
        tracker.handleDeepLink(
          Uri.parse('https://ksn.tesoy.online/?error=access_denied'),
        ),
        isTrue,
      );
      final notices = tracker.takePendingNotices();
      expect(notices.single.landing, isNull);
    });

    test('non-auth URIs are ignored', () {
      final tracker = AuthLandingTracker.instance;
      expect(
        tracker.handleDeepLink(Uri.parse('https://ksn.tesoy.online/lot/silay')),
        isFalse,
      );
      expect(
        tracker.handleDeepLink(
          Uri.parse('ksnpropertyfinder://auth-callback/unknown'),
        ),
        isFalse,
      );
      expect(
        tracker.handleDeepLink(Uri.parse('otherapp://auth-callback/confirm')),
        isFalse,
      );
      expect(tracker.takePendingNotices(), isEmpty);
    });

    test('oauth callback codes are consumed without a landing or notice', () {
      final tracker = AuthLandingTracker.instance;
      expect(
        tracker.handleDeepLink(
          Uri.parse('ksnpropertyfinder://auth-callback/oauth?code=abc'),
        ),
        isTrue,
      );
      expect(tracker.pending, isNull);
      expect(tracker.consumeLanding(), isNull);
      expect(tracker.takePendingNotices(), isEmpty);
    });

    test('oauth access denied and failures become callback failures', () {
      final tracker = AuthLandingTracker.instance;
      expect(
        tracker.handleDeepLink(
          Uri.parse(
            'ksnpropertyfinder://auth-callback/oauth?error=access_denied',
          ),
        ),
        isTrue,
      );
      var notices = tracker.takePendingNotices();
      expect(notices.single.oauthFailure?.issue, OAuthCallbackIssue.cancelled);
      expect(
        notices.single.oauthFailure?.message,
        googleSignInCancelledMessage,
      );

      expect(
        tracker.handleDeepLink(
          Uri.parse(
            'ksnpropertyfinder://auth-callback/oauth?error=server_error&error_description=provider+failed',
          ),
        ),
        isTrue,
      );
      notices = tracker.takePendingNotices();
      expect(notices.single.oauthFailure?.issue, OAuthCallbackIssue.failed);
      expect(notices.single.oauthFailure?.message, googleSignInFailedMessage);
    });

    test('oauth callbacks without a code or error fail safely', () {
      final tracker = AuthLandingTracker.instance;
      expect(
        tracker.handleDeepLink(
          Uri.parse('ksnpropertyfinder://auth-callback/oauth'),
        ),
        isTrue,
      );
      final notices = tracker.takePendingNotices();
      expect(notices.single.oauthFailure?.issue, OAuthCallbackIssue.failed);
    });

    test('latest queued notice wins', () {
      final tracker = AuthLandingTracker.instance;
      tracker.handleDeepLink(
        Uri.parse('ksnpropertyfinder://auth-callback/confirm?error=denied'),
      );
      tracker.handleDeepLink(
        Uri.parse('ksnpropertyfinder://auth-callback/recovery?error=denied'),
      );
      final latest = tracker.takeLatestNotice();
      expect(latest?.landing, AuthLanding.recovery);
      expect(tracker.takeLatestNotice(), isNull);
    });
  });
}
