import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import '../models/models.dart';
import 'auth_errors.dart';
import 'auth_landing.dart';
import 'auth_models.dart';
import 'auth_service.dart';
import 'avatar_prep.dart';

enum AuthStatus { loading, signedOut, signedIn }

class AuthState {
  const AuthState({
    this.status = AuthStatus.loading,
    this.profile,
    this.recovery = false,
    this.landing,
    this.linkNotice,
    this.oauthFailure,
    this.pendingProfileSetup = false,
    this.pendingProfileAccountType = kAccountTypeBuyer,
  });

  const AuthState.signedOut({this.linkNotice, this.oauthFailure})
    : status = AuthStatus.signedOut,
      profile = null,
      recovery = false,
      landing = null,
      pendingProfileSetup = false,
      pendingProfileAccountType = kAccountTypeBuyer;

  final AuthStatus status;
  final KsnProfile? profile;
  final bool recovery;
  final AuthLanding? landing;
  final AuthLinkNotice? linkNotice;
  final OAuthCallbackFailure? oauthFailure;

  /// True after a new-account OAuth sign-in until the user finishes or skips
  /// profile setup.
  final bool pendingProfileSetup;
  final String pendingProfileAccountType;

  bool get isSignedIn => status == AuthStatus.signedIn && profile != null;
  bool get isActiveAgent => isSignedIn && profile!.isActiveAgent;

  /// True while an active advisor is working in the agent workspace. Switching
  /// to the buyer persona keeps the server entitlement but returns the app to
  /// buyer routes.
  bool get isAgentMode =>
      isActiveAgent && profile!.accountType == kAccountTypeAgent;
  bool get isAdmin => isSignedIn && profile!.isAdmin;
  UserRole get role => isAgentMode ? UserRole.agent : UserRole.buyer;
  bool get isRecovery => isSignedIn && recovery;

  AuthState copyWith({
    AuthStatus? status,
    KsnProfile? profile,
    bool clearProfile = false,
    bool? recovery,
    AuthLanding? landing,
    bool clearLanding = false,
    AuthLinkNotice? linkNotice,
    bool clearLinkNotice = false,
    OAuthCallbackFailure? oauthFailure,
    bool clearOAuthFailure = false,
    bool? pendingProfileSetup,
    String? pendingProfileAccountType,
  }) {
    return AuthState(
      status: status ?? this.status,
      profile: clearProfile ? null : (profile ?? this.profile),
      recovery: recovery ?? this.recovery,
      landing: clearLanding ? null : (landing ?? this.landing),
      linkNotice: clearLinkNotice ? null : (linkNotice ?? this.linkNotice),
      oauthFailure: clearOAuthFailure
          ? null
          : (oauthFailure ?? this.oauthFailure),
      pendingProfileSetup: pendingProfileSetup ?? this.pendingProfileSetup,
      pendingProfileAccountType:
          pendingProfileAccountType ?? this.pendingProfileAccountType,
    );
  }
}

final authServiceProvider = Provider<AuthService>((ref) {
  if (!SupabaseConfig.isConfigured) {
    return const UnconfiguredAuthService();
  }
  try {
    if (!Supabase.instance.isInitialized) {
      return const UnconfiguredAuthService();
    }
    return SupabaseAuthService(Supabase.instance.client);
  } catch (_) {
    return const UnconfiguredAuthService();
  }
});

final authProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);

class AuthNotifier extends Notifier<AuthState> {
  final List<StreamSubscription<Object?>> _subscriptions = [];
  bool _disposed = false;
  bool _avatarBusy = false;
  bool _googlePending = false;
  bool _googleSignUp = false;
  String _googleAccountType = kAccountTypeBuyer;
  int _googleAttempt = 0;

  @override
  AuthState build() {
    final service = ref.watch(authServiceProvider);
    _disposed = false;
    _subscriptions.add(
      service.authEvents.listen(_onAuthEvent, onError: (_) {}),
    );
    _subscriptions.add(
      service.linkNotices.listen(_onLinkNotice, onError: (_) {}),
    );
    ref.onDispose(() {
      _disposed = true;
      for (final subscription in _subscriptions) {
        subscription.cancel();
      }
      _subscriptions.clear();
    });
    Future.microtask(_bootstrap);
    return const AuthState();
  }

  AuthService get _service => ref.read(authServiceProvider);

  void _set(AuthState next) {
    if (_disposed) return;
    state = next;
  }

  Future<void> _bootstrap() async {
    final service = _service;
    final landing = service.consumePendingLanding();
    final queuedNotice = service.takePendingLinkNotice();
    final queuedOAuthFailure = queuedNotice?.oauthFailure;
    final queuedLinkNotice = queuedOAuthFailure == null ? queuedNotice : null;
    AuthState next = state.copyWith(
      linkNotice: queuedLinkNotice,
      clearLinkNotice: queuedLinkNotice == null && state.linkNotice == null,
      oauthFailure: queuedOAuthFailure,
      clearOAuthFailure:
          queuedOAuthFailure == null && state.oauthFailure == null,
    );
    try {
      final snapshot = await service.restoreSession();
      if (_disposed) return;
      if (snapshot == null) {
        if (landing != null) {
          next = AuthState.signedOut(
            linkNotice: AuthLinkNotice(landing: landing),
          );
        } else {
          next = next.copyWith(status: AuthStatus.signedOut);
        }
      } else {
        next = AuthState(
          status: AuthStatus.signedIn,
          profile: snapshot.profile,
          recovery: landing == AuthLanding.recovery,
          landing: landing,
          linkNotice: next.linkNotice,
          oauthFailure: next.oauthFailure,
        );
      }
    } catch (_) {
      next = AuthState.signedOut(linkNotice: next.linkNotice);
    }
    _set(next);
  }

  Future<void> _onAuthEvent(AuthEventKind kind) async {
    final service = _service;
    switch (kind) {
      case AuthEventKind.signedOut:
        _googlePending = false;
        _googleAttempt++;
        _set(AuthState.signedOut(linkNotice: state.linkNotice));
      case AuthEventKind.signedIn:
        final landing = service.consumePendingLanding();
        final recovery = landing == AuthLanding.recovery;
        final pendingProfileSetup = _googlePending && _googleSignUp;
        final pendingAccountType = pendingProfileSetup
            ? _googleAccountType
            : kAccountTypeBuyer;
        _googlePending = false;
        _googleSignUp = false;
        KsnProfile? profile;
        try {
          profile = await service.refreshProfile();
        } catch (_) {
          profile = null;
        }
        if (_disposed) return;
        if (profile == null) {
          _set(AuthState.signedOut(linkNotice: state.linkNotice));
          return;
        }
        _set(
          AuthState(
            status: AuthStatus.signedIn,
            profile: profile,
            recovery: recovery,
            landing: landing,
            linkNotice: state.linkNotice,
            oauthFailure: state.oauthFailure,
            pendingProfileSetup: pendingProfileSetup,
            pendingProfileAccountType: pendingAccountType,
          ),
        );
      case AuthEventKind.passwordRecovery:
        service.consumePendingLanding();
        KsnProfile? profile = state.profile;
        if (profile == null) {
          try {
            profile = await service.refreshProfile();
          } catch (_) {
            profile = null;
          }
        }
        if (_disposed) return;
        _set(
          AuthState(
            status: profile != null ? AuthStatus.signedIn : state.status,
            profile: profile,
            recovery: true,
            landing: AuthLanding.recovery,
            linkNotice: state.linkNotice,
          ),
        );
      case AuthEventKind.userUpdated:
        try {
          final profile = await service.refreshProfile();
          if (_disposed) return;
          if (profile != null) {
            _set(state.copyWith(profile: profile));
          }
        } catch (_) {}
      case AuthEventKind.initialSession:
        break;
    }
  }

  void _onLinkNotice(AuthLinkNotice notice) {
    if (notice.oauthFailure != null) {
      _googlePending = false;
      _set(
        state.copyWith(
          oauthFailure: notice.oauthFailure,
          clearLinkNotice: true,
        ),
      );
      return;
    }
    _set(state.copyWith(linkNotice: notice));
  }

  void clearLinkNotice() {
    _set(state.copyWith(clearLinkNotice: true));
  }

  void clearOAuthFailure() {
    _set(state.copyWith(clearOAuthFailure: true));
  }

  void dismissProfileSetup() {
    _set(state.copyWith(pendingProfileSetup: false));
  }

  Future<bool> signInWithGoogle({
    required bool signUp,
    String accountType = kAccountTypeBuyer,
  }) async {
    final attempt = ++_googleAttempt;
    _googlePending = false;
    _googleSignUp = signUp;
    _googleAccountType = kAccountTypeValues.contains(accountType)
        ? accountType
        : kAccountTypeBuyer;
    final launched = await _service.signInWithGoogle();
    if (launched && attempt == _googleAttempt) {
      _googlePending = true;
    }
    return launched;
  }

  void cancelGoogleSignIn() {
    _googleAttempt++;
    _googlePending = false;
    _googleSignUp = false;
  }

  void consumeLanding() {
    _set(state.copyWith(clearLanding: true));
  }

  Future<void> refreshProfile() async {
    try {
      final profile = await _service.refreshProfile();
      if (_disposed) return;
      if (profile == null) {
        _set(AuthState.signedOut(linkNotice: state.linkNotice));
      } else {
        _set(state.copyWith(profile: profile));
      }
    } catch (_) {}
  }

  Future<void> signIn({required String email, required String password}) async {
    final snapshot = await _service.signIn(email: email, password: password);
    _set(
      AuthState(
        status: AuthStatus.signedIn,
        profile: snapshot.profile,
        linkNotice: state.linkNotice,
      ),
    );
  }

  Future<SignUpResult> signUp({
    required String email,
    required String password,
    required String name,
    String phone = '',
    String intent = 'browsing',
    String accountType = kAccountTypeBuyer,
  }) async {
    final result = await _service.signUp(
      email: email,
      password: password,
      name: name,
      phone: phone,
      intent: intent,
      accountType: accountType,
    );
    if (result.snapshot != null) {
      _set(
        AuthState(
          status: AuthStatus.signedIn,
          profile: result.snapshot!.profile,
          linkNotice: state.linkNotice,
        ),
      );
    }
    return result;
  }

  Future<void> completeProfile({
    required String accountType,
    required String sellerType,
    required String phone,
  }) async {
    final current = _requireProfile();
    final updated = await _service.completeProfile(
      current: current,
      accountType: accountType,
      sellerType: sellerType,
      phone: phone,
    );
    _set(state.copyWith(profile: updated, pendingProfileSetup: false));
  }

  Future<void> signOut() async {
    await _service.signOut();
    _set(AuthState.signedOut(linkNotice: state.linkNotice));
  }

  Future<void> deleteAccount() async {
    await _service.deleteAccount();
    _set(AuthState.signedOut(linkNotice: state.linkNotice));
  }

  Future<void> requestPasswordReset(String email) async {
    await _service.requestPasswordReset(email);
  }

  Future<void> resendConfirmation(String email) async {
    await _service.resendConfirmation(email);
  }

  Future<void> updatePasswordAfterReset(String password) async {
    await _service.updatePasswordAfterReset(password);
    _set(const AuthState.signedOut());
  }

  Future<void> cancelPasswordReset() async {
    await _service.cancelPasswordReset();
    _set(const AuthState.signedOut());
  }

  Future<void> changePassword({
    required String email,
    required String currentPassword,
    required String newPassword,
  }) async {
    await _service.changePassword(
      email: email,
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
  }

  KsnProfile _requireProfile() {
    final profile = state.profile;
    if (profile == null) {
      throw const AuthFailure('Please sign in again and try that action.');
    }
    return profile;
  }

  Future<void> updateProfile({
    required String name,
    required String phone,
    required String location,
    required String bio,
    required String avatarTone,
    required String intent,
  }) async {
    final current = _requireProfile();
    final updated = await _service.updateProfile(
      current: current,
      name: name,
      phone: phone,
      location: location,
      bio: bio,
      avatarTone: avatarTone,
      intent: intent,
    );
    _set(state.copyWith(profile: updated));
  }

  Future<void> updatePreferences(UserPreferences preferences) async {
    final current = _requireProfile();
    final updated = await _service.updatePreferences(
      current: current,
      preferences: preferences,
    );
    _set(state.copyWith(profile: updated));
  }

  Future<void> updateAgentProfile({
    required String name,
    required String phone,
    required String location,
    required String bio,
    required String agencyName,
    required String sellerType,
    required String prcLicenseNo,
    required String dhsudRegNo,
    required String supervisingBrokerPrc,
    required String licenseValidUntil,
    required bool leadSmsAlerts,
  }) async {
    final current = _requireProfile();
    final updated = await _service.updateAgentProfile(
      current: current,
      name: name,
      phone: phone,
      location: location,
      bio: bio,
      agencyName: agencyName,
      sellerType: sellerType,
      prcLicenseNo: prcLicenseNo,
      dhsudRegNo: dhsudRegNo,
      supervisingBrokerPrc: supervisingBrokerPrc,
      licenseValidUntil: licenseValidUntil,
      leadSmsAlerts: leadSmsAlerts,
    );
    _set(state.copyWith(profile: updated));
  }

  Future<void> switchPersona(String accountType) async {
    final current = _requireProfile();
    final updated = await _service.setPersona(
      current: current,
      accountType: accountType,
    );
    _set(state.copyWith(profile: updated));
  }

  Future<void> changeAvatar(PreparedAvatar prepared) async {
    if (_avatarBusy) {
      throw const AuthFailure(
        'Your photo is already being updated. Please wait.',
      );
    }
    final current = _requireProfile();
    _avatarBusy = true;
    try {
      final updated = await _service.changeAvatar(
        current: current,
        prepared: prepared,
      );
      _set(state.copyWith(profile: updated));
    } finally {
      _avatarBusy = false;
    }
  }

  Future<void> removeAvatar() async {
    if (_avatarBusy) {
      throw const AuthFailure(
        'Your photo is already being updated. Please wait.',
      );
    }
    final current = _requireProfile();
    _avatarBusy = true;
    try {
      final updated = await _service.removeAvatar(current: current);
      _set(state.copyWith(profile: updated));
    } finally {
      _avatarBusy = false;
    }
  }
}
