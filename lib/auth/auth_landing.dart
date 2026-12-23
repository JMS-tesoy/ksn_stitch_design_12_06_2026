import 'dart:async';

import '../config/supabase_config.dart';

enum AuthLanding { confirm, recovery }

class AuthLinkNotice {
  const AuthLinkNotice({required this.landing, this.expired = true});

  final AuthLanding? landing;
  final bool expired;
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
