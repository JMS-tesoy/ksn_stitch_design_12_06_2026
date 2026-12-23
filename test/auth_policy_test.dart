import 'package:flutter_test/flutter_test.dart';
import 'package:ksn_stitch_design_12_06_2026/auth/auth_policy.dart';

void main() {
  group('email policy', () {
    test('normalizes trim and lowercase', () {
      expect(normalizeEmail('  Maya@Example.COM '), 'maya@example.com');
    });

    test('requires an address', () {
      expect(emailError(''), 'Enter your email address.');
      expect(emailError('   '), 'Enter your email address.');
    });

    test('rejects malformed addresses with the shared message', () {
      const invalid =
          'Enter a valid email address (for example, you@email.com).';
      for (final value in [
        'maya',
        'maya@',
        '@example.com',
        'maya@example',
        'maya@example.c',
        'maya..santos@example.com',
        '.maya@example.com',
        'maya.@example.com',
        'maya santos@example.com',
        'maya@exa_mple.com',
        'maya@-example.com',
        'maya@example..com',
      ]) {
        expect(emailError(value), invalid, reason: value);
      }
    });

    test('accepts common valid addresses', () {
      expect(emailError('you@email.com'), isNull);
      expect(emailError('maya.santos+land@sub.example.co'), isNull);
    });

    test('enforces length limits', () {
      final longLocal = '${'a' * 65}@example.com';
      expect(emailError(longLocal), 'That email address is too long.');
      final longTotal = '${'a' * 60}@${'b' * 60}.${'c' * 60}.${'d' * 80}.com';
      expect(longTotal.length, greaterThan(254));
      expect(emailError(longTotal), 'That email address is too long.');
    });
  });

  group('phone policy', () {
    test('normalizes PH mobile formats', () {
      expect(normalizePhone('0917 123 4567'), '+639171234567');
      expect(normalizePhone('(0917) 123-4567'), '+639171234567');
      expect(normalizePhone('639171234567'), '+639171234567');
      expect(normalizePhone('+63 917 123 4567'), '+639171234567');
      expect(normalizePhone('+1 (415) 555-0100'), '+14155550100');
    });

    test('rejects invalid formats', () {
      expect(normalizePhone(''), isNull);
      expect(normalizePhone('12345'), isNull);
      expect(normalizePhone('0817 123 4567'), isNull);
      expect(normalizePhone('0917 123 4567 ext 9'), isNull);
      expect(normalizePhone('+63 +63 917'), isNull);
    });

    test('reports shared error copy', () {
      expect(phoneError(''), 'Enter your mobile number.');
      expect(
        phoneError('123'),
        'Enter a valid mobile number, like +63 917 000 0000.',
      );
      expect(phoneError('0917 123 4567'), isNull);
    });
  });

  group('password policy', () {
    const email = 'maya@example.com';
    const name = 'Maya Santos';

    test('checks all shared requirements', () {
      final checks = passwordChecks('Fresh!Land2026', email: email, name: name);
      expect(checks.map((c) => c.label).toList(), [
        'At least 10 characters',
        'One lowercase letter',
        'One uppercase letter',
        'One number',
        'One symbol (e.g. ! @ # \$ %)',
        "Doesn't include your name or email",
        'Not a common or repetitive password',
      ]);
      expect(checks.every((c) => c.met), isTrue);
    });

    test('blocks weak, personal and predictable passwords', () {
      expect(newPasswordError(''), 'Enter a password.');
      expect(
        newPasswordError('weak', email: email, name: name),
        'Use at least 10 characters for your password.',
      );
      expect(
        newPasswordError('abcdefghij', email: email, name: name),
        'Add an uppercase letter, a lowercase letter, a number, and a symbol.',
      );
      expect(
        newPasswordError('Maya!Land2026', email: email, name: name),
        'Avoid using your name or email in your password.',
      );
      expect(
        newPasswordError('maya2026!Land', email: email, name: name),
        'Avoid using your name or email in your password.',
      );
      expect(
        newPasswordError('P@ssw0rd!2026', email: email, name: name),
        'That password is too predictable. Avoid repeated characters or common words.',
      );
      expect(
        newPasswordError('Ksn123!Ksn123', email: email, name: name),
        'That password is too predictable. Avoid repeated characters or common words.',
      );
      expect(
        newPasswordError('Aaaaaaaa!1', email: email, name: name),
        'That password is too predictable. Avoid repeated characters or common words.',
      );
    });

    test('rejects passwords over 72 UTF-8 bytes', () {
      expect(
        newPasswordError('Aa1!${'x' * 70}', email: email, name: name),
        'Use 72 characters or fewer for your password.',
      );
      expect(
        newPasswordError('Aa1!${'é' * 40}', email: email, name: name),
        'Use 72 characters or fewer for your password.',
      );
    });

    test('accepts a strong non-personal password', () {
      expect(
        newPasswordError('Fresh!Land2026', email: email, name: name),
        isNull,
      );
    });

    test('strength score and labels match the shared ladder', () {
      expect(passwordStrength('').label, 'Use 10+ characters');
      expect(passwordStrength('abc').label, 'Too weak — keep going');
      expect(passwordStrength('abcdefghij').label, 'Fair — add variety');
      expect(passwordStrength('Abcdefghij').label, 'Good password');
      final strong = passwordStrength(
        'Fresh!Land2026',
        email: email,
        name: name,
      );
      expect(strong.score, 4);
      expect(strong.label, 'Strong password');
      final reusedPersonal = passwordStrength(
        'Maya!Land2026',
        email: email,
        name: name,
      );
      expect(reusedPersonal.score, 3);
      expect(reusedPersonal.label, 'Good password');
    });
  });
}
