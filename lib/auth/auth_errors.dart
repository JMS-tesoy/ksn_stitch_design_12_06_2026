enum AuthErrorContext {
  signIn,
  signUp,
  resetRequest,
  resend,
  passwordUpdate,
  currentPassword,
  account,
}

const Set<String> kProtectedDemoEmails = {
  'maria@example.com',
  'maya@ksnland.ph',
};

bool isProtectedDemoEmail(String email) =>
    kProtectedDemoEmails.contains(email.trim().toLowerCase());

class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

String _rawMessage(Object error) {
  if (error is AuthFailure) return error.message;
  try {
    final dynamic dynamicError = error;
    final dynamic message = dynamicError.message;
    if (message is String) return message;
  } catch (_) {}
  return error.toString();
}

String authErrorMessage(Object error, AuthErrorContext context) {
  final raw = _rawMessage(error);
  final lower = raw.toLowerCase();

  bool has(List<String> needles) => needles.any(lower.contains);

  if (has(['invalid login credentials'])) {
    return context == AuthErrorContext.currentPassword
        ? 'Current password is incorrect.'
        : 'Incorrect email or password.';
  }
  if (has(['email not confirmed'])) {
    return 'Please confirm your email before signing in.';
  }
  if (has([
    'already registered',
    'already been registered',
    'user already exists',
  ])) {
    return 'An account already exists for this email. Try signing in instead.';
  }
  if (has(['rate limit', 'too many', 'over_email_send_rate_limit'])) {
    return 'Too many attempts. Please wait a few minutes and try again.';
  }
  if (has(['demo_account_protected', 'demo accounts cannot'])) {
    return 'Demo accounts cannot be changed or deleted.';
  }
  if (has([
    'weak password',
    'password should',
    'too short',
    'pwned',
    'password classes',
  ])) {
    return 'Choose a stronger password with at least 10 characters, including upper- and lowercase letters, a number, and a symbol.';
  }
  if (has([
    'otp_expired',
    'email link is invalid',
    'expired',
    'token is invalid',
    'invalid or has expired',
  ])) {
    return 'This link is invalid or has expired. Request a new one.';
  }
  if (has([
    'same password',
    'should be different',
    'different from the old password',
  ])) {
    return 'Choose a password different from your current one.';
  }
  if (has([
    'socket',
    'network',
    'failed host lookup',
    'connection',
    'timeout',
  ])) {
    return 'We could not reach the server. Check your connection and try again.';
  }
  if (has(['unauthenticated', 'account_not_found', 'user not found'])) {
    return context == AuthErrorContext.passwordUpdate
        ? 'Your reset session has expired. Request a new link.'
        : 'Please sign in again and try that action.';
  }

  switch (context) {
    case AuthErrorContext.signIn:
      return 'Unable to sign in. Please try again.';
    case AuthErrorContext.signUp:
      return 'Unable to create your account. Please try again.';
    case AuthErrorContext.resetRequest:
      return 'We could not send the reset email. Please try again.';
    case AuthErrorContext.resend:
      return 'We could not resend the confirmation email. Please try again.';
    case AuthErrorContext.passwordUpdate:
      return 'We could not update your password. Please try again.';
    case AuthErrorContext.currentPassword:
      return 'We could not verify your current password. Please try again.';
    case AuthErrorContext.account:
      return 'Something went wrong. Please try again.';
  }
}
