import 'dart:async';

import '../config/supabase_config.dart';

enum AuthLanding { confirm, recovery }

const googleSignInCancelledMessage =
    'Google sign-in was cancelled. Try again or use email and password.';
const googleSignInFailedMessage =
    'We could not complete Google sign-in. Please try again or use email and password.';

enum OAuthCallbackIssue { cancelled, failed }

class OAuthCallbackFailure {
  const OAuthCallbackFailure(this.issue);

  final OAuthCallbackIssue issue;

  String get message => switch (issue) {
    OAuthCallbackIssue.cancelled => googleSignInCancelledMessage,
    OAuthCallbackIssue.failed => googleSignInFailedMessage,
  };
}

class AuthLinkNotice {
  const AuthLinkNotice({
    required this.landing,
    this.expired = true,
    this.oauthFailure,
  });

  final AuthLanding? landing;
  final bool expired;
  final OAuthCallbackFailure? oauthFailure;
}

class PendingAuthLanding {
  PendingAuthLanding(this.landing);

  final AuthLanding landing;
  Timer? timer;
}

bool _hasAuthParams(Map<String, String> params) =>
    params.containsKey('access_token') ||
    params.containsKey('code') ||
    params.containsKey('error') ||
    params.containsKey('error_code') ||
    params.containsKey('error_description');

Map<String, String> _mergedParams(Uri uri) {
  final merged = <String, String>{};
  merged.addAll(uri.queryParameters);
  if (uri.fragment.isNotEmpty) {
    merged.addAll(Uri.splitQueryString(uri.fragment));
  }
  return merged;
}

class AuthLandingTracker {
  AuthLandingTracker._();

  static final AuthLandingTracker instance = AuthLandingTracker._();

  static const Duration fallbackDelay = Duration(seconds: 8);

  PendingAuthLanding? _pending;
  final List<AuthLinkNotice> _queuedNotices = [];
  final StreamController<AuthLinkNotice> _noticeController =
      StreamController<AuthLinkNotice>.broadcast();

  Stream<AuthLinkNotice> get linkNotices => _noticeController.stream;

  PendingAuthLanding? get pending => _pending;

  bool handleDeepLink(Uri uri) {
    final params = _mergedParams(uri);
    if (_isOAuthCallback(uri)) {
      final failure = _oauthFailureFor(params);
      if (failure != null) {
        _emitNotice(AuthLinkNotice(landing: null, oauthFailure: failure));
      }
      return true;
    }
    final customLanding = _customLandingFor(uri);
    if (customLanding != null) {
      final hasError =
          params.containsKey('error') ||
          params.containsKey('error_code') ||
          params.containsKey('error_description');
      if (hasError) {
        _emitNotice(AuthLinkNotice(landing: customLanding));
        return true;
      }
      final pending = PendingAuthLanding(customLanding);
      pending.timer = Timer(fallbackDelay, () {
        if (identical(_pending, pending)) {
          _pending = null;
          _emitNotice(AuthLinkNotice(landing: customLanding));
        }
      });
      _pending = pending;
      return true;
    }
    if (_hasAuthParams(params)) {
      final hasError =
          params.containsKey('error') ||
          params.containsKey('error_code') ||
          params.containsKey('error_description');
      if (hasError) {
        _emitNotice(const AuthLinkNotice(landing: null));
      }
      return true;
    }
    return false;
  }

  bool _isOAuthCallback(Uri uri) {
    if (uri.scheme != SupabaseConfig.appScheme) return false;
    if (uri.host != SupabaseConfig.appCallbackHost) return false;
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    return segments.isNotEmpty && segments.first == 'oauth';
  }

  OAuthCallbackFailure? _oauthFailureFor(Map<String, String> params) {
    final hasError =
        params.containsKey('error') ||
        params.containsKey('error_code') ||
        params.containsKey('error_description');
    if (hasError) {
      final code = (params['error'] ?? params['error_code'] ?? '')
          .toLowerCase();
      final description = (params['error_description'] ?? '').toLowerCase();
      if (code == 'access_denied' ||
          code == 'cancelled' ||
          description.contains('denied') ||
          description.contains('cancel')) {
        return const OAuthCallbackFailure(OAuthCallbackIssue.cancelled);
      }
      return const OAuthCallbackFailure(OAuthCallbackIssue.failed);
    }
    final hasCredential =
        params.containsKey('code') || params.containsKey('access_token');
    return hasCredential
        ? null
        : const OAuthCallbackFailure(OAuthCallbackIssue.failed);
  }

  AuthLanding? _customLandingFor(Uri uri) {
    if (uri.scheme != SupabaseConfig.appScheme) return null;
    if (uri.host != SupabaseConfig.appCallbackHost) return null;
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.isEmpty) return null;
    if (segments.first == 'confirm') return AuthLanding.confirm;
    if (segments.first == 'recovery') return AuthLanding.recovery;
    return null;
  }

  AuthLanding? consumeLanding() {
    final pending = _pending;
    if (pending == null) return null;
    pending.timer?.cancel();
    _pending = null;
    return pending.landing;
  }

  void _emitNotice(AuthLinkNotice notice) {
    if (_noticeController.hasListener) {
      _noticeController.add(notice);
    } else {
      _queuedNotices.add(notice);
    }
  }

  List<AuthLinkNotice> takePendingNotices() {
    final copy = List<AuthLinkNotice>.from(_queuedNotices);
    _queuedNotices.clear();
    return copy;
  }

  AuthLinkNotice? takeLatestNotice() {
    if (_queuedNotices.isEmpty) return null;
    final latest = _queuedNotices.last;
    _queuedNotices.clear();
    return latest;
  }

  void resetForTest() {
    _pending?.timer?.cancel();
    _pending = null;
    _queuedNotices.clear();
  }
}

bool authDeepLinkPredicate(Uri uri) {
  return AuthLandingTracker.instance.handleDeepLink(uri);
}
