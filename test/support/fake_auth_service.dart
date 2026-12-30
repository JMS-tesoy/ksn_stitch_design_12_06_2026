import 'dart:async';
import 'dart:typed_data';

import 'package:ksn_stitch_design_12_06_2026/auth/auth_controller.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_landing.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_models.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_service.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/avatar_prep.dart';
import 'package:ksn_stitch_design_12_06_2026/models/models.dart';

KsnProfile testProfile({
  String id = 'buyer-1',
  String name = 'Maya Santos',
  String email = 'buyer@example.com',
  String phone = '+639171234567',
  UserRole role = UserRole.buyer,
  String agentStatus = 'none',
  String? accountType,
  String sellerType = '',
  bool emailConfirmed = true,
  UserPreferences preferences = const UserPreferences(),
}) => KsnProfile(
  id: id,
  name: name,
  email: email,
  phone: phone,
  location: 'Bacolod City',
  bio: 'Looking for a quiet lot.',
  role: role,
  agentStatus: agentStatus,
  accountType:
      accountType ??
      (role == UserRole.agent ? kAccountTypeAgent : kAccountTypeBuyer),
  sellerType: sellerType,
  intent: 'home',
  preferences: preferences,
  verified: true,
  memberSince: '2026-01-15',
  emailConfirmed: emailConfirmed,
);

AuthState testAuthState(KsnProfile profile, {bool recovery = false}) =>
    AuthState(
      status: AuthStatus.signedIn,
      profile: profile,
      recovery: recovery,
    );

class FakeAuthService implements AuthService {
  bool available = true;

  KsnProfile? restoreProfile;

  AuthLanding? pendingLanding;
  AuthLinkNotice? pendingNotice;

  AuthSnapshot? signInSnapshot;
  Object? signInError;

  bool googleResult = true;
  Object? googleError;
  Completer<bool>? googleCompleter;

  SignUpResult signUpResult = const SignUpResult(confirmationRequired: true);
  Object? signUpError;

  Object? deleteError;
  Object? changePasswordError;
  Object? updateProfileError;
  Object? updateAgentProfileError;
  Object? setPersonaError;
  Object? completeProfileError;
  Object? changeAvatarError;
  Completer<KsnProfile>? changeAvatarCompleter;

  final StreamController<AuthEventKind> _events =
      StreamController<AuthEventKind>.broadcast(sync: true);
  final StreamController<AuthLinkNotice> _notices =
      StreamController<AuthLinkNotice>.broadcast(sync: true);

  final Map<String, int> calls = {};
  final List<Object?> log = [];

  void _record(String name, [Object? arg]) {
    calls[name] = (calls[name] ?? 0) + 1;
    log.add([name, arg]);
  }

  void emitEvent(AuthEventKind kind) => _events.add(kind);
  void emitNotice(AuthLinkNotice notice) => _notices.add(notice);

  @override
  bool get isAvailable => available;

  @override
  Stream<AuthEventKind> get authEvents => _events.stream;

  @override
  Stream<AuthLinkNotice> get linkNotices => _notices.stream;

  @override
  AuthLanding? consumePendingLanding() {
    final value = pendingLanding;
    pendingLanding = null;
    return value;
  }

  @override
  AuthLinkNotice? takePendingLinkNotice() {
    final value = pendingNotice;
    pendingNotice = null;
    return value;
  }

  @override
  Future<AuthSnapshot?> restoreSession() async {
    _record('restoreSession');
    final profile = restoreProfile;
    return profile == null ? null : AuthSnapshot(profile: profile);
  }

  @override
  Future<AuthSnapshot> signIn({
    required String email,
    required String password,
  }) async {
    _record('signIn', {'email': email, 'password': password});
    if (signInError != null) throw signInError!;
    final snapshot = signInSnapshot ?? AuthSnapshot(profile: testProfile());
    restoreProfile = snapshot.profile;
    return snapshot;
  }

  @override
  Future<bool> signInWithGoogle() async {
    _record('signInWithGoogle');
    final completer = googleCompleter;
    if (completer != null) {
      googleCompleter = null;
      return completer.future;
    }
    if (googleError != null) throw googleError!;
    return googleResult;
  }

  @override
  Future<SignUpResult> signUp({
    required String email,
    required String password,
    required String name,
    String phone = '',
    String intent = 'browsing',
    String accountType = kAccountTypeBuyer,
  }) async {
    _record('signUp', {
      'email': email,
      'password': password,
      'name': name,
      'phone': phone,
      'intent': intent,
      'accountType': accountType,
    });
    if (signUpError != null) throw signUpError!;
    if (signUpResult.snapshot != null) {
      final profile = signUpResult.snapshot!.profile.copyWith(
        accountType: accountType,
      );
      restoreProfile = profile;
      return SignUpResult(
        confirmationRequired: false,
        snapshot: AuthSnapshot(profile: profile),
      );
    }
    return signUpResult;
  }

  @override
  Future<KsnProfile> completeProfile({
    required KsnProfile current,
    required String accountType,
    required String sellerType,
    required String phone,
  }) async {
    _record('completeProfile', {
      'accountType': accountType,
      'sellerType': sellerType,
      'phone': phone,
    });
    if (completeProfileError != null) throw completeProfileError!;
    final updated = current.copyWith(
      accountType: accountType,
      sellerType: sellerType,
      phone: phone,
    );
    restoreProfile = updated;
    return updated;
  }

  @override
  Future<void> signOut() async {
    _record('signOut');
    restoreProfile = null;
  }

  @override
  Future<void> deleteAccount() async {
    _record('deleteAccount');
    if (deleteError != null) throw deleteError!;
    restoreProfile = null;
  }

  @override
  Future<void> requestPasswordReset(String email) async {
    _record('requestPasswordReset', email);
  }

  @override
  Future<void> resendConfirmation(String email) async {
    _record('resendConfirmation', email);
  }

  @override
  Future<void> updatePasswordAfterReset(String password) async {
    _record('updatePasswordAfterReset', password);
    restoreProfile = null;
  }

  @override
  Future<void> cancelPasswordReset() async {
    _record('cancelPasswordReset');
    restoreProfile = null;
  }

  @override
  Future<void> changePassword({
    required String email,
    required String currentPassword,
    required String newPassword,
  }) async {
    _record('changePassword', {
      'email': email,
      'currentPassword': currentPassword,
      'newPassword': newPassword,
    });
    if (changePasswordError != null) throw changePasswordError!;
  }

  @override
  Future<KsnProfile> updateProfile({
    required KsnProfile current,
    required String name,
    required String phone,
    required String location,
    required String bio,
    required String avatarTone,
    required String intent,
  }) async {
    _record('updateProfile', {
      'name': name,
      'phone': phone,
      'location': location,
      'bio': bio,
      'avatarTone': avatarTone,
      'intent': intent,
    });
    if (updateProfileError != null) throw updateProfileError!;
    final updated = current.copyWith(
      name: name,
      phone: phone,
      location: location,
      bio: bio,
      avatarTone: avatarTone,
      intent: intent,
    );
    restoreProfile = updated;
    return updated;
  }

  @override
  Future<KsnProfile> updatePreferences({
    required KsnProfile current,
    required UserPreferences preferences,
  }) async {
    _record('updatePreferences', preferences);
    final updated = current.copyWith(preferences: preferences);
    restoreProfile = updated;
    return updated;
  }

  @override
  Future<KsnProfile> updateAgentProfile({
    required KsnProfile current,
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
    _record('updateAgentProfile', {
      'name': name,
      'phone': phone,
      'location': location,
      'bio': bio,
      'agencyName': agencyName,
      'sellerType': sellerType,
      'prcLicenseNo': prcLicenseNo,
      'dhsudRegNo': dhsudRegNo,
      'supervisingBrokerPrc': supervisingBrokerPrc,
      'licenseValidUntil': licenseValidUntil,
      'leadSmsAlerts': leadSmsAlerts,
    });
    if (updateAgentProfileError != null) throw updateAgentProfileError!;
    final updated = current.copyWith(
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
    restoreProfile = updated;
    return updated;
  }

  String _dormantSellerType = '';

  @override
  Future<KsnProfile> setPersona({
    required KsnProfile current,
    required String accountType,
  }) async {
    _record('setPersona', accountType);
    if (setPersonaError != null) throw setPersonaError!;
    if (accountType == kAccountTypeBuyer) {
      if (current.sellerType.isNotEmpty) {
        _dormantSellerType = current.sellerType;
      }
    } else if (_dormantSellerType.isEmpty) {
      _dormantSellerType = current.sellerType;
    }
    final updated = current.copyWith(
      accountType: accountType,
      sellerType: accountType == kAccountTypeBuyer
          ? ''
          : (_dormantSellerType.isEmpty ? current.sellerType : _dormantSellerType),
    );
    restoreProfile = updated;
    return updated;
  }

  @override
  Future<KsnProfile> changeAvatar({
    required KsnProfile current,
    required PreparedAvatar prepared,
  }) async {
    _record('changeAvatar', prepared);
    if (changeAvatarError != null) throw changeAvatarError!;
    final completer = changeAvatarCompleter;
    if (completer != null) {
      final updated = await completer.future;
      restoreProfile = updated;
      return updated;
    }
    final updated = current.copyWith(avatarPath: '${current.id}/new.webp');
    restoreProfile = updated;
    return updated;
  }

  @override
  Future<KsnProfile> removeAvatar({required KsnProfile current}) async {
    _record('removeAvatar');
    if (changeAvatarError != null) throw changeAvatarError!;
    final updated = current.copyWith(clearAvatarPath: true);
    restoreProfile = updated;
    return updated;
  }

  @override
  Future<KsnProfile?> refreshProfile() async {
    _record('refreshProfile');
    return restoreProfile;
  }

  Future<void> dispose() async {
    await _events.close();
    await _notices.close();
  }
}

PreparedAvatar fakePreparedAvatar() => PreparedAvatar(
  bytes: Uint8List.fromList([
    0x52,
    0x49,
    0x46,
    0x46,
    0,
    0,
    0,
    0,
    0x57,
    0x45,
    0x42,
    0x50,
  ]),
  contentType: 'image/webp',
);
