import 'package:supabase/supabase.dart';

String _rawMessage(Object? error) {
  if (error == null) return '';
  if (error is PostgrestException) return error.message;
  if (error is AuthException) return error.message;
  return error.toString();
}

const _viewingCodes = {
  'SLOT_TAKEN': 'That time was just taken. Please pick another slot.',
  'DATE_OUT_OF_WINDOW': 'Pick a date within the next 75 days.',
  'DATE_CLOSED': 'Advisors do not hold visits on Sundays.',
  'INVALID_STATE': 'This visit can no longer be changed.',
  'VIEWING_NOT_FOUND': 'We could not find that visit.',
  'NAME_REQUIRED': 'Please enter your name.',
  'EMAIL_REQUIRED': 'Please enter your email.',
  'UNAUTHENTICATED': 'Please sign in to manage visits.',
};

const _messageCodes = {
  'INVALID_BODY': 'Write a message before sending.',
  'LISTING_NOT_FOUND': 'This listing is no longer available.',
  'THREAD_NOT_FOUND': 'We could not find that conversation.',
  'UNAUTHENTICATED': 'Please sign in to send messages.',
};

String _mapCodes(String message, Map<String, String> codes, String fallback) {
  for (final entry in codes.entries) {
    if (message.contains(entry.key)) return entry.value;
  }
  if (message.trim().isEmpty) return fallback;
  // Postgres / PostgREST internals are not useful to buyers.
  if (message.contains('row-level security') ||
      message.contains('violates') ||
      message.contains('duplicate key')) {
    return fallback;
  }
  return message;
}

String viewingErrorMessage(Object error) => _mapCodes(
  _rawMessage(error),
  _viewingCodes,
  'Something went wrong with your visit. Please try again.',
);

String messageErrorMessage(Object error) => _mapCodes(
  _rawMessage(error),
  _messageCodes,
  'Unable to send your message. Please try again.',
);

String repositoryErrorMessage(
  Object? error, [
  String fallback = 'Something went wrong. Please check your connection and try again.',
]) {
  final message = _rawMessage(error);
  if (message.contains('row-level security') ||
      message.contains('violates') ||
      message.contains('duplicate key') ||
      message.contains('JWT') ||
      message.contains('schema cache')) {
    return fallback;
  }
  return message.trim().isEmpty ? fallback : message;
}

/// User-facing failure thrown by provider actions after mapping raw errors.
class KsnActionException implements Exception {
  const KsnActionException(this.message);
  final String message;
  @override
  String toString() => message;
}
