import 'dart:convert';

class PasswordCheck {
  const PasswordCheck(this.label, this.met);

  final String label;
  final bool met;
}

const String _personalHint = "Doesn't include your name or email";
const String _predictableHint = 'Not a common or repetitive password';

final RegExp _localShape = RegExp(r"^[A-Za-z0-9!#$%&'*+/=?^_`{|}~.-]+$");
final RegExp _domainLabel = RegExp(
  r'^[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?$',
);
final RegExp _tldShape = RegExp(r'^[A-Za-z]{2,}$');
final RegExp _allowedPhoneChars = RegExp(r'^[\d+().\s-]+$');

String normalizeEmail(String input) => input.trim().toLowerCase();

String? emailError(String input) {
  final value = input.trim();
  if (value.isEmpty) return 'Enter your email address.';
  if (value.length > 254) return 'That email address is too long.';
  if (RegExp(r'\s').hasMatch(value)) {
    return 'Enter a valid email address (for example, you@email.com).';
  }
  final parts = value.split('@');
  if (parts.length != 2) {
    return 'Enter a valid email address (for example, you@email.com).';
  }
  final local = parts[0];
  final domain = parts[1];
  if (local.isEmpty) {
    return 'Enter a valid email address (for example, you@email.com).';
  }
  if (local.length > 64) return 'That email address is too long.';
  if (!_localShape.hasMatch(local) ||
      local.startsWith('.') ||
      local.endsWith('.') ||
      local.contains('..')) {
    return 'Enter a valid email address (for example, you@email.com).';
  }
  final labels = domain.split('.');
  if (labels.length < 2) {
    return 'Enter a valid email address (for example, you@email.com).';
  }
  if (!labels.every(_domainLabel.hasMatch)) {
    return 'Enter a valid email address (for example, you@email.com).';
  }
  if (!_tldShape.hasMatch(labels.last)) {
    return 'Enter a valid email address (for example, you@email.com).';
  }
  return null;
}

const String phoneHint = '+63 917 000 0000';

String? normalizePhone(String input) {
  final raw = input.trim();
  if (raw.isEmpty || !_allowedPhoneChars.hasMatch(raw)) return null;
  if ('+'.allMatches(raw).length > 1) return null;
  final cleaned = raw.replaceAll(RegExp(r'[\s().-]'), '');
  if (cleaned.isEmpty) return null;
  if (cleaned.startsWith('+')) {
    final digits = cleaned.substring(1);
    if (RegExp(r'^[1-9]\d{7,14}$').hasMatch(digits)) return '+$digits';
    return null;
  }
  if (RegExp(r'^09\d{9}$').hasMatch(cleaned)) {
    return '+63${cleaned.substring(1)}';
  }
  if (RegExp(r'^639\d{9}$').hasMatch(cleaned)) return '+$cleaned';
  return null;
}

String? phoneError(String input) {
  if (input.trim().isEmpty) return 'Enter your mobile number.';
  if (normalizePhone(input) == null) {
    return 'Enter a valid mobile number, like $phoneHint.';
  }
  return null;
}

String _leetToLetters(String value) {
  var out = value.toLowerCase();
  out = out.replaceAll(RegExp(r'[@4]'), 'a');
  out = out.replaceAll('0', 'o');
  out = out.replaceAll(RegExp(r'[1!|]'), 'i');
  out = out.replaceAll('3', 'e');
  out = out.replaceAll(RegExp(r'[5$]'), 's');
  return out.replaceAll(RegExp(r'[^a-z]'), '');
}

const List<String> _commonFragments = [
  'password',
  'qwerty',
  'asdfgh',
  'letmein',
  'welcome',
  'admin',
  'iloveyou',
  'changeme',
  'abc123',
  '123456',
  '654321',
  '111111',
  '000000',
  'ksn123',
  'ksnproperty',
];

bool isPredictablePassword(String value) {
  final lowered = value.toLowerCase();
  if (lowered.split('').toSet().length < 5) return true;
  final compact = lowered.replaceAll(RegExp(r'[^a-z0-9]'), '');
  final leet = _leetToLetters(value);
  return _commonFragments.any(
    (fragment) => compact.contains(fragment) || leet.contains(fragment),
  );
}

List<String> _personalTokens({String email = '', String name = ''}) {
  final tokens = <String>[];
  final normalized = email.trim().toLowerCase();
  final local = normalized.split('@').first;
  if (normalized.contains('@') && local.length >= 4) tokens.add(local);
  for (final part in name.toLowerCase().split(RegExp(r'[^a-z0-9]+'))) {
    if (part.length >= 4) tokens.add(part);
  }
  return tokens;
}

bool isPersonalPassword(String value, {String email = '', String name = ''}) {
  final lowered = value.toLowerCase();
  return _personalTokens(
    email: email,
    name: name,
  ).any((token) => lowered.contains(token));
}

List<PasswordCheck> passwordChecks(
  String password, {
  String email = '',
  String name = '',
}) {
  return [
    PasswordCheck(
      'At least 10 characters',
      password.length >= 10 && utf8.encode(password).length <= 72,
    ),
    PasswordCheck('One lowercase letter', RegExp(r'[a-z]').hasMatch(password)),
    PasswordCheck('One uppercase letter', RegExp(r'[A-Z]').hasMatch(password)),
    PasswordCheck('One number', RegExp(r'\d').hasMatch(password)),
    PasswordCheck(
      'One symbol (e.g. ! @ # \$ %)',
      RegExp(r'[^A-Za-z0-9\s]').hasMatch(password),
    ),
    PasswordCheck(
      _personalHint,
      !isPersonalPassword(password, email: email, name: name),
    ),
    PasswordCheck(_predictableHint, !isPredictablePassword(password)),
  ];
}

String? newPasswordError(
  String password, {
  String email = '',
  String name = '',
}) {
  if (password.isEmpty) return 'Enter a password.';
  if (password.length < 10) {
    return 'Use at least 10 characters for your password.';
  }
  if (utf8.encode(password).length > 72) {
    return 'Use 72 characters or fewer for your password.';
  }
  final hasLower = RegExp(r'[a-z]').hasMatch(password);
  final hasUpper = RegExp(r'[A-Z]').hasMatch(password);
  final hasNumber = RegExp(r'\d').hasMatch(password);
  final hasSymbol = RegExp(r'[^A-Za-z0-9\s]').hasMatch(password);
  if (!hasLower || !hasUpper || !hasNumber || !hasSymbol) {
    return 'Add an uppercase letter, a lowercase letter, a number, and a symbol.';
  }
  if (isPersonalPassword(password, email: email, name: name)) {
    return 'Avoid using your name or email in your password.';
  }
  if (isPredictablePassword(password)) {
    return 'That password is too predictable. Avoid repeated characters or common words.';
  }
  return null;
}

class PasswordStrength {
  const PasswordStrength(this.score, this.label);

  final int score;
  final String label;
}

PasswordStrength passwordStrength(
  String password, {
  String email = '',
  String name = '',
}) {
  if (password.isEmpty) {
    return const PasswordStrength(0, 'Use 10+ characters');
  }
  final checks = passwordChecks(password, email: email, name: name);
  bool met(String label) => checks.firstWhere((c) => c.label == label).met;
  var score = 0;
  if (met('At least 10 characters')) score += 1;
  if (met('One lowercase letter') && met('One uppercase letter')) score += 1;
  if (met('One number') && met('One symbol (e.g. ! @ # \$ %)')) score += 1;
  if (met(_personalHint) &&
      met(_predictableHint) &&
      utf8.encode(password).length <= 72) {
    score += 1;
  }
  if (score <= 1) return PasswordStrength(score, 'Too weak — keep going');
  if (score == 2) return PasswordStrength(score, 'Fair — add variety');
  if (score == 3) return PasswordStrength(score, 'Good password');
  return PasswordStrength(score, 'Strong password');
}
