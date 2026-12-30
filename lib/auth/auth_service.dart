import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import 'auth_errors.dart';
import 'auth_landing.dart';
import 'auth_models.dart';
import 'auth_policy.dart';
import 'avatar_prep.dart';

enum AuthEventKind {
  signedIn,
  signedOut,
  userUpdated,
  passwordRecovery,
  initialSession,
}

class AuthSnapshot {
  const AuthSnapshot({required this.profile});

  final KsnProfile profile;

  bool get isAdmin => profile.isAdmin;
}

class SignUpResult {
  const SignUpResult({required this.confirmationRequired, this.snapshot});

  final bool confirmationRequired;
  final AuthSnapshot? snapshot;
}

String authFailureMessage(Object error) {
  if (error is AuthFailure) return error.message;
  if (error is AvatarPrepException) return error.message;
  if (error is StorageException) {
    final status = error.statusCode ?? '';
    final lower = error.message.toLowerCase();
    if (status == '413' ||
        lower.contains('maximum allowed size') ||
        lower.contains('exceeded')) {
      return 'That photo is larger than the 5 MB upload limit. Choose a smaller image.';
    }
    return 'We could not upload that photo. Check your connection and try again.';
  }
  if (error is PostgrestException) {
    if (error.code == '42501') {
      return 'You can only use a photo uploaded to your own account.';
    }
    return 'Something went wrong. Please try again.';
  }
  return authErrorMessage(error, AuthErrorContext.account);
}

abstract class AuthService {
  bool get isAvailable;

  Stream<AuthEventKind> get authEvents;
  Stream<AuthLinkNotice> get linkNotices;

  AuthLanding? consumePendingLanding();
  AuthLinkNotice? takePendingLinkNotice();

  Future<AuthSnapshot?> restoreSession();
  Future<AuthSnapshot> signIn({
    required String email,
    required String password,
  });
  Future<bool> signInWithGoogle();
  Future<SignUpResult> signUp({
    required String email,
    required String password,
    required String name,
    String phone = '',
    String intent = 'browsing',
    String accountType = kAccountTypeBuyer,
  });
  Future<KsnProfile> completeProfile({
    required KsnProfile current,
    required String accountType,
    required String sellerType,
    required String phone,
  });
  Future<void> signOut();
  Future<void> deleteAccount();
  Future<void> requestPasswordReset(String email);
  Future<void> resendConfirmation(String email);
  Future<void> updatePasswordAfterReset(String password);
  Future<void> cancelPasswordReset();
  Future<void> changePassword({
    required String email,
    required String currentPassword,
    required String newPassword,
  });
  Future<KsnProfile> updateProfile({
    required KsnProfile current,
    required String name,
    required String phone,
    required String location,
    required String bio,
    required String avatarTone,
    required String intent,
  });
  Future<KsnProfile> updatePreferences({
    required KsnProfile current,
    required UserPreferences preferences,
  });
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
  });
  Future<KsnProfile> setPersona({
    required KsnProfile current,
    required String accountType,
  });
  Future<KsnProfile> changeAvatar({
    required KsnProfile current,
    required PreparedAvatar prepared,
  });
  Future<KsnProfile> removeAvatar({required KsnProfile current});
  Future<KsnProfile?> refreshProfile();
}

class AuthServiceException implements Exception {
  const AuthServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}

class SupabaseAuthService implements AuthService {
  SupabaseAuthService(this._client);

  final SupabaseClient _client;

  @override
  bool get isAvailable => true;

  @override
  Stream<AuthEventKind> get authEvents {
    return _client.auth.onAuthStateChange
        .map<AuthEventKind?>((state) {
          switch (state.event) {
            case AuthChangeEvent.signedIn:
              return AuthEventKind.signedIn;
            case AuthChangeEvent.signedOut:
              return AuthEventKind.signedOut;
            case AuthChangeEvent.userUpdated:
              return AuthEventKind.userUpdated;
            case AuthChangeEvent.passwordRecovery:
              return AuthEventKind.passwordRecovery;
            case AuthChangeEvent.initialSession:
              return AuthEventKind.initialSession;
            default:
              return null;
          }
        })
        .where((event) => event != null)
        .cast<AuthEventKind>();
  }

  @override
  Stream<AuthLinkNotice> get linkNotices =>
      AuthLandingTracker.instance.linkNotices;

  @override
  AuthLanding? consumePendingLanding() =>
      AuthLandingTracker.instance.consumeLanding();

  @override
  AuthLinkNotice? takePendingLinkNotice() =>
      AuthLandingTracker.instance.takeLatestNotice();

  KsnProfile _mapProfile(User user, Map<String, dynamic> row) {
    return KsnProfile.fromRow(
      row,
      email: user.email ?? '',
      emailConfirmed: user.emailConfirmedAt != null,
      isAdmin: user.appMetadata['ksn_role'] == 'admin',
    );
  }

  Future<KsnProfile> _fetchProfile(User user) async {
    final row = await _client
        .from('profiles')
        .select()
        .eq('id', user.id)
        .single();
    return _mapProfile(user, Map<String, dynamic>.from(row as Map));
  }

  Future<AuthSnapshot> _snapshotFor(User user) async {
    final profile = await _fetchProfile(user);
    return AuthSnapshot(profile: profile);
  }

  @override
  Future<AuthSnapshot?> restoreSession() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    final session = _client.auth.currentSession;
    if (session == null) return null;
    try {
      return await _snapshotFor(user);
    } on AuthException {
      return null;
    } catch (error) {
      throw AuthFailure(authErrorMessage(error, AuthErrorContext.account));
    }
  }

  @override
  Future<AuthSnapshot> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _client.auth.signInWithPassword(
        email: normalizeEmail(email),
        password: password,
      );
      final user = response.user;
      if (user == null) {
        throw const AuthFailure('Incorrect email or password.');
      }
      return await _snapshotFor(user);
    } catch (error) {
      throw AuthFailure(authErrorMessage(error, AuthErrorContext.signIn));
    }
  }

  @override
  Future<bool> signInWithGoogle() async {
    try {
      return await _client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: SupabaseConfig.oauthRedirect,
        authScreenLaunchMode: LaunchMode.platformDefault,
      );
    } catch (error) {
      throw AuthFailure(
        error is AuthFailure
            ? error.message
            : 'We could not open Google sign-in. Check that a browser is available and try again.',
      );
    }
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
    try {
      final response = await _client.auth.signUp(
        email: normalizeEmail(email),
        password: password,
        emailRedirectTo: SupabaseConfig.confirmRedirect,
        data: {
          'name': name.trim(),
          'phone': normalizePhone(phone) ?? '',
          'intent': intent,
          'account_type': kAccountTypeValues.contains(accountType)
              ? accountType
              : kAccountTypeBuyer,
        },
      );
      final user = response.user;
      if (user == null) {
        return const SignUpResult(confirmationRequired: true);
      }
      if (response.session == null) {
        return const SignUpResult(confirmationRequired: true);
      }
      return SignUpResult(
        confirmationRequired: false,
        snapshot: await _snapshotFor(user),
      );
    } on AuthFailure {
      rethrow;
    } catch (error) {
      throw AuthFailure(authErrorMessage(error, AuthErrorContext.signUp));
    }
  }

  static String _completeProfileFailure(Object error) {
    if (error is AuthFailure) return error.message;
    if (error is PostgrestException) {
      final raw = error.message.toUpperCase();
      if (raw.contains('INVALID_PHONE')) {
        return 'Enter a valid mobile number, like $phoneHint.';
      }
      if (raw.contains('INVALID_SELLER_TYPE')) {
        return 'Choose a valid seller type.';
      }
      if (raw.contains('INVALID_ACCOUNT_TYPE')) {
        return 'Choose a valid account role.';
      }
      if (error.code == '42501') {
        return 'Please sign in again and try that action.';
      }
    }
    return authErrorMessage(error, AuthErrorContext.account);
  }

  @override
  Future<KsnProfile> completeProfile({
    required KsnProfile current,
    required String accountType,
    required String sellerType,
    required String phone,
  }) async {
    try {
      final dynamic result = await _client.rpc(
        'complete_my_profile',
        params: {
          'p_account_type': accountType,
          'p_seller_type': sellerType,
          'p_phone': normalizePhone(phone) ?? '',
        },
      );
      final Map<String, dynamic> row;
      if (result is Map) {
        row = Map<String, dynamic>.from(result);
      } else if (result is List && result.isNotEmpty && result.first is Map) {
        row = Map<String, dynamic>.from(result.first as Map);
      } else {
        throw const AuthFailure(
          'We could not save your profile. Please try again.',
        );
      }
      return KsnProfile.fromRow(
        row,
        email: current.email,
        emailConfirmed: current.emailConfirmed,
        isAdmin: current.isAdmin,
      );
    } catch (error) {
      throw AuthFailure(_completeProfileFailure(error));
    }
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
    try {
      final dynamic result = await _client.rpc(
        'update_my_agent_profile',
        params: {
          'p_name': name.trim(),
          'p_phone': normalizePhone(phone) ?? '',
          'p_location': location.trim(),
          'p_bio': bio.trim(),
          'p_agency_name': agencyName.trim(),
          'p_seller_type': sellerType,
          'p_prc_license_no': prcLicenseNo.trim(),
          'p_dhsud_reg_no': dhsudRegNo.trim(),
          'p_supervising_broker_prc': supervisingBrokerPrc.trim(),
          'p_license_valid_until': licenseValidUntil.trim(),
          'p_lead_sms_alerts': leadSmsAlerts,
        },
      );
      return _agentProfileResult(result, current);
    } catch (error) {
      throw AuthFailure(_agentProfileFailure(error));
    }
  }

  @override
  Future<KsnProfile> setPersona({
    required KsnProfile current,
    required String accountType,
  }) async {
    try {
      final dynamic result = await _client.rpc(
        'set_my_persona',
        params: {'p_account_type': accountType},
      );
      return _agentProfileResult(result, current);
    } catch (error) {
      throw AuthFailure(_agentProfileFailure(error));
    }
  }

  KsnProfile _agentProfileResult(dynamic result, KsnProfile current) {
    final Map<String, dynamic> row;
    if (result is Map) {
      row = Map<String, dynamic>.from(result);
    } else if (result is List && result.isNotEmpty && result.first is Map) {
      row = Map<String, dynamic>.from(result.first as Map);
    } else {
      throw const AuthFailure(
        'We could not save your profile. Please try again.',
      );
    }
    return KsnProfile.fromRow(
      row,
      email: current.email,
      emailConfirmed: current.emailConfirmed,
      isAdmin: current.isAdmin,
    );
  }

  static String _agentProfileFailure(Object error) {
    if (error is AuthFailure) return error.message;
    if (error is PostgrestException) {
      final raw = error.message.toUpperCase();
      if (raw.contains('INVALID_PHONE')) {
        return 'Enter a valid mobile number, like $phoneHint.';
      }
      if (raw.contains('INVALID_NAME')) {
        return 'Enter your full legal name.';
      }
      if (raw.contains('INVALID_LOCATION') ||
          raw.contains('INVALID_BIO') ||
          raw.contains('INVALID_AGENCY')) {
        return 'Check the highlighted details and try again.';
      }
      if (raw.contains('INVALID_SELLER_TYPE')) {
        return 'Choose a valid seller type.';
      }
      if (raw.contains('INVALID_PRC_LICENSE') ||
          raw.contains('INVALID_DHSUD') ||
          raw.contains('INVALID_SUPERVISING_BROKER')) {
        return 'Keep licence and registration numbers under 40 characters.';
      }
      if (raw.contains('SUPERVISING_BROKER_REQUIRED')) {
        return 'Add your supervising broker’s PRC number.';
      }
      if (raw.contains('INVALID_LICENSE_DATE')) {
        return 'Enter the licence expiry date as YYYY-MM-DD.';
      }
      if (raw.contains('INVALID_ACCOUNT_TYPE')) {
        return 'Choose a valid account role.';
      }
      if (raw.contains('AGENT_ACCESS_REQUIRED')) {
        return 'Only active KSN advisors can edit this profile.';
      }
      if (error.code == '42501') {
        return 'Please sign in again and try that action.';
      }
    }
    return authErrorMessage(error, AuthErrorContext.account);
  }

  @override
  Future<void> signOut() async {
    try {
      await _client.auth.signOut(scope: SignOutScope.global);
    } catch (error) {
      throw AuthFailure(authErrorMessage(error, AuthErrorContext.account));
    }
  }

  @override
  Future<void> deleteAccount() async {
    try {
      final user = _client.auth.currentUser;
      final previous = user == null
          ? null
          : (await _client
                .from('profiles')
                .select('avatar_path')
                .eq('id', user.id)
                .maybeSingle())?['avatar_path'];
      await _client.rpc('delete_my_account');
      if (user != null && previous is String && previous.isNotEmpty) {
        await _removeAvatarObject(user.id, previous);
      }
      await _client.auth.signOut(scope: SignOutScope.local);
    } catch (error) {
      throw AuthFailure(authErrorMessage(error, AuthErrorContext.account));
    }
  }

  @override
  Future<void> requestPasswordReset(String email) async {
    final normalized = normalizeEmail(email);
    try {
      await _client.auth.resetPasswordForEmail(
        normalized,
        redirectTo: SupabaseConfig.recoveryRedirect,
      );
    } catch (error) {
      throw AuthFailure(authErrorMessage(error, AuthErrorContext.resetRequest));
    }
  }

  @override
  Future<void> resendConfirmation(String email) async {
    final normalized = normalizeEmail(email);
    try {
      await _client.auth.resend(
        type: OtpType.signup,
        email: normalized,
        emailRedirectTo: SupabaseConfig.confirmRedirect,
      );
    } catch (error) {
      throw AuthFailure(authErrorMessage(error, AuthErrorContext.resend));
    }
  }

  @override
  Future<void> updatePasswordAfterReset(String password) async {
    try {
      await _client.auth.updateUser(UserAttributes(password: password));
      try {
        await _client.auth.signOut(scope: SignOutScope.global);
      } catch (_) {}
      try {
        await _client.auth.signOut(scope: SignOutScope.local);
      } catch (_) {}
    } catch (error) {
      throw AuthFailure(
        authErrorMessage(error, AuthErrorContext.passwordUpdate),
      );
    }
  }

  @override
  Future<void> cancelPasswordReset() async {
    try {
      await _client.auth.signOut(scope: SignOutScope.local);
    } catch (_) {}
  }

  @override
  Future<void> changePassword({
    required String email,
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      await _client.auth.signInWithPassword(
        email: normalizeEmail(email),
        password: currentPassword,
      );
    } catch (error) {
      throw AuthFailure(
        authErrorMessage(error, AuthErrorContext.currentPassword),
      );
    }
    try {
      await _client.auth.updateUser(UserAttributes(password: newPassword));
    } catch (error) {
      throw AuthFailure(
        authErrorMessage(error, AuthErrorContext.passwordUpdate),
      );
    }
    try {
      await _client.auth.signOut(scope: SignOutScope.others);
    } catch (_) {}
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
    try {
      final row = await _client
          .from('profiles')
          .update({
            'name': name.trim(),
            'phone': phone.trim(),
            'location': location.trim(),
            'bio': bio.trim(),
            'avatar_tone': avatarTone,
            'intent': intent,
          })
          .eq('id', current.id)
          .select()
          .single();
      return KsnProfile.fromRow(
        Map<String, dynamic>.from(row as Map),
        email: current.email,
        emailConfirmed: current.emailConfirmed,
        isAdmin: current.isAdmin,
      );
    } catch (error) {
      throw AuthFailure(authErrorMessage(error, AuthErrorContext.account));
    }
  }

  @override
  Future<KsnProfile> updatePreferences({
    required KsnProfile current,
    required UserPreferences preferences,
  }) async {
    try {
      final row = await _client
          .from('profiles')
          .update({'preferences': preferences.toJson()})
          .eq('id', current.id)
          .select()
          .single();
      return KsnProfile.fromRow(
        Map<String, dynamic>.from(row as Map),
        email: current.email,
        emailConfirmed: current.emailConfirmed,
        isAdmin: current.isAdmin,
      );
    } catch (error) {
      throw AuthFailure(authErrorMessage(error, AuthErrorContext.account));
    }
  }

  Future<void> _removeAvatarObject(String ownerId, String path) async {
    if (!isOwnAvatarPath(path, ownerId)) return;
    try {
      await _client.storage.from('avatars').remove([path]);
    } catch (_) {}
  }

  @override
  Future<KsnProfile> changeAvatar({
    required KsnProfile current,
    required PreparedAvatar prepared,
  }) async {
    final path = newAvatarPath(current.id);
    var uploaded = false;
    try {
      await _client.storage
          .from('avatars')
          .uploadBinary(
            path,
            prepared.bytes,
            fileOptions: const FileOptions(
              cacheControl: '300',
              contentType: 'image/webp',
              upsert: false,
            ),
          );
      uploaded = true;
      final dynamic previous = await _client.rpc(
        'set_my_avatar',
        params: {'p_path': path},
      );
      if (previous is String && previous.isNotEmpty && previous != path) {
        await _removeAvatarObject(current.id, previous);
      } else if (previous == null &&
          current.avatarPath != null &&
          current.avatarPath != path) {
        await _removeAvatarObject(current.id, current.avatarPath!);
      }
      return current.copyWith(avatarPath: path);
    } catch (error) {
      if (uploaded) await _removeAvatarObject(current.id, path);
      throw AuthFailure(authFailureMessage(error));
    }
  }

  @override
  Future<KsnProfile> removeAvatar({required KsnProfile current}) async {
    try {
      final dynamic previous = await _client.rpc(
        'set_my_avatar',
        params: {'p_path': null},
      );
      final path = previous is String && previous.isNotEmpty
          ? previous
          : current.avatarPath;
      if (path != null && path.isNotEmpty) {
        await _removeAvatarObject(current.id, path);
      }
      return current.copyWith(clearAvatarPath: true);
    } catch (error) {
      if (error is PostgrestException && error.code == '42501') {
        throw const AuthFailure(
          'You can only use a photo uploaded to your own account.',
        );
      }
      throw const AuthFailure(
        'We could not update your profile photo. Please try again.',
      );
    }
  }

  @override
  Future<KsnProfile?> refreshProfile() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    try {
      return await _fetchProfile(user);
    } catch (error) {
      throw AuthFailure(authErrorMessage(error, AuthErrorContext.account));
    }
  }
}

class UnconfiguredAuthService implements AuthService {
  const UnconfiguredAuthService();

  static const _message =
      'The shared backend is not configured for this build.';

  @override
  bool get isAvailable => false;

  @override
  Stream<AuthEventKind> get authEvents => const Stream.empty();

  @override
  Stream<AuthLinkNotice> get linkNotices => const Stream.empty();

  @override
  AuthLanding? consumePendingLanding() => null;

  @override
  AuthLinkNotice? takePendingLinkNotice() => null;

  @override
  Future<AuthSnapshot?> restoreSession() async => null;

  @override
  Future<AuthSnapshot> signIn({
    required String email,
    required String password,
  }) async => throw const AuthFailure(_message);

  @override
  Future<bool> signInWithGoogle() async => throw const AuthFailure(_message);

  @override
  Future<SignUpResult> signUp({
    required String email,
    required String password,
    required String name,
    String phone = '',
    String intent = 'browsing',
    String accountType = kAccountTypeBuyer,
  }) async => throw const AuthFailure(_message);

  @override
  Future<KsnProfile> completeProfile({
    required KsnProfile current,
    required String accountType,
    required String sellerType,
    required String phone,
  }) async => throw const AuthFailure(_message);

  @override
  Future<void> signOut() async => throw const AuthFailure(_message);

  @override
  Future<void> deleteAccount() async => throw const AuthFailure(_message);

  @override
  Future<void> requestPasswordReset(String email) async =>
      throw const AuthFailure(_message);

  @override
  Future<void> resendConfirmation(String email) async =>
      throw const AuthFailure(_message);

  @override
  Future<void> updatePasswordAfterReset(String password) async =>
      throw const AuthFailure(_message);

  @override
  Future<void> cancelPasswordReset() async {}

  @override
  Future<void> changePassword({
    required String email,
    required String currentPassword,
    required String newPassword,
  }) async => throw const AuthFailure(_message);

  @override
  Future<KsnProfile> updateProfile({
    required KsnProfile current,
    required String name,
    required String phone,
    required String location,
    required String bio,
    required String avatarTone,
    required String intent,
  }) async => throw const AuthFailure(_message);

  @override
  Future<KsnProfile> updatePreferences({
    required KsnProfile current,
    required UserPreferences preferences,
  }) async => throw const AuthFailure(_message);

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
  }) async => throw const AuthFailure(_message);

  @override
  Future<KsnProfile> setPersona({
    required KsnProfile current,
    required String accountType,
  }) async => throw const AuthFailure(_message);

  @override
  Future<KsnProfile> changeAvatar({
    required KsnProfile current,
    required PreparedAvatar prepared,
  }) async => throw const AuthFailure(_message);

  @override
  Future<KsnProfile> removeAvatar({required KsnProfile current}) async =>
      throw const AuthFailure(_message);

  @override
  Future<KsnProfile?> refreshProfile() async => null;
}
