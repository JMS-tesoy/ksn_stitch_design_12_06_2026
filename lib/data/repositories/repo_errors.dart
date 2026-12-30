import 'package:supabase/supabase.dart';

String _rawMessage(Object? error) {
  if (error == null) return '';
  if (error is PostgrestException) return error.message;
  if (error is AuthException) return error.message;
  return error.toString();
}

const _viewingCodes = {
  'SLOT_TAKEN': 'That time was just taken. Please pick another slot.',
  'INVALID_SLOT': 'Pick one of the available visit times.',
  'DATE_OUT_OF_WINDOW': 'Pick a date within the next 75 days.',
  'DATE_CLOSED': 'Advisors do not hold visits on Sundays.',
  'INVALID_VISIT_FORMAT': 'Pick In-person or Live video walk for this visit.',
  'LISTING_NOT_FOUND': 'This listing is no longer available.',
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

const _offerCodes = {
  'AGENT_ACCESS_REQUIRED': 'Only active KSN advisors can respond to offers.',
  'INVALID_ACTION': 'That offer action is not supported.',
  'INVALID_COUNTER':
      'Enter a counteroffer at or above the buyer’s offer and no more than 120% of the asking price.',
  'INVALID_REVISION':
      'Enter a revised offer at or above your current offer and no more than the seller’s counter.',
  'OFFER_EXPIRED':
      'This counteroffer has expired. Make a new offer to continue.',
  'RESERVATION_ACTIVE':
      'This listing has an active reservation from another buyer. Resolve it before accepting or releasing this offer.',
  'LISTING_RESERVED':
      'This parcel is already reserved and is not accepting new offers.',
  'LISTING_UNDER_OFFER': 'This parcel is already under an accepted offer.',
  'INVALID_STATE': 'This offer can no longer be changed.',
  'OFFER_ALREADY_ACTIVE':
      'This parcel already has an active offer from another buyer.',
  'OFFER_TOO_HIGH': 'Your offer cannot exceed 120% of the asking price.',
  'CANNOT_OFFER_OWN_LISTING': 'You cannot make an offer on your own listing.',
  'INVALID_AMOUNT': 'Enter an offer of at least ₱100,000.',
  'INVALID_TERMS': 'Choose how you plan to pay.',
  'INVALID_MESSAGE': 'Keep your note under 400 characters.',
  'INVALID_NAME': 'Enter the name for this offer.',
  'INVALID_EMAIL': 'Enter a valid email address.',
  'INVALID_PHONE': 'Enter a valid phone number.',
  'OFFER_NOT_FOUND': 'We could not find that offer.',
  'OFFER_NOT_SUBMITTED': 'This offer has already been reviewed.',
  'OFFER_NOT_COUNTERED': 'This offer is not awaiting a response.',
  'OFFER_ALREADY_ACCEPTED':
      'This offer was already accepted and cannot be withdrawn.',
  'INVALID_RESPONSE': 'Choose whether to accept or decline the counteroffer.',
  'LISTING_NOT_FOUND': 'This listing is no longer available.',
  'UNAUTHENTICATED': 'Please sign in to manage offers.',
};

const _reservationCodes = {
  'AGENT_ACCESS_REQUIRED': 'Only active KSN advisors can manage reservations.',
  'ADVISOR_ONLY': 'Only the listing’s advisor can advance a reservation.',
  'INVALID_ACTION': 'That reservation action is not supported.',
  'LISTING_RESERVED': 'This parcel is already reserved.',
  'LISTING_UNDER_OFFER': 'This parcel is already under an accepted offer.',
  'RESERVATION_ACTIVE': 'This reservation is still active.',
  'RESERVATION_ALREADY_ACTIVE':
      'This parcel already has an active reservation.',
  'CANNOT_RESERVE_OWN_LISTING': 'You cannot reserve your own listing.',
  'INVALID_STATE': 'This reservation can no longer be changed.',
  'INVALID_METHOD': 'Choose a payment method.',
  'INVALID_NAME': 'Enter the name for this reservation.',
  'INVALID_EMAIL': 'Enter a valid email address.',
  'INVALID_PHONE': 'Enter a valid phone number.',
  'RESERVATION_NOT_FOUND': 'We could not find that reservation.',
  'LISTING_NOT_FOUND': 'This listing is no longer available.',
  'UNAUTHENTICATED': 'Please sign in to manage reservations.',
};

const _agentListingCodes = {
  'UNAUTHENTICATED': 'Please sign in to manage listings.',
  'AGENT_ACCESS_REQUIRED': 'Only active KSN advisors can manage listings.',
  'INVALID_TITLE': 'Titles must be 8 to 90 characters.',
  'INVALID_CITY': 'Choose a city.',
  'INVALID_BARANGAY': 'Enter a barangay between 2 and 40 characters.',
  'INVALID_PROPERTY_TYPE': 'Choose a supported land type.',
  'INVALID_PRICE': 'Enter an asking price of at least ₱500,000.',
  'INVALID_AREA': 'Enter a lot area of at least 100 m².',
  'INVALID_DESCRIPTION': 'Keep the description under 500 characters.',
  'INVALID_TITLE_STATUS': 'Choose a valid title status.',
  'INVALID_IMAGE': 'Choose a cover photo.',
  'INVALID_PROVINCE': 'Choose Negros Oriental or Negros Occidental.',
  'INVALID_PAYMENT_TERMS': 'Choose a valid set of payment terms.',
  'INVALID_UTILITIES': 'Keep the utilities and access notes short.',
  'INVALID_COORDINATES': 'Tap the map to pin a valid lot location.',
  'INVALID_DOCUMENTS':
      'We could not attach those listing documents. Upload them again.',
  'INVALID_DECISION': 'That listing review decision is not supported.',
  'LISTING_UPLOAD_TOO_LARGE': 'That file is larger than the 5 MB upload limit.',
  'LISTING_UPLOAD_FAILED':
      'We could not upload that file. Check your connection and try again.',
  'INVALID_STATUS_TRANSITION': 'That status change is not allowed.',
  'INVALID_STATUS': 'That status is not allowed.',
  'LISTING_NOT_FOUND': 'We could not find that listing.',
  'LISTING_CREATE_CONFLICT':
      'We could not create your listing because of a title conflict. Please try again.',
  'LISTING_NOT_DRAFT':
      'Only drafts can be deleted. Pause or mark the listing sold instead.',
};

const _leadCodes = {
  'UNAUTHENTICATED': 'Please sign in to manage leads.',
  'AGENT_ACCESS_REQUIRED': 'Only active KSN advisors can manage leads.',
  'LEAD_NOT_FOUND': 'We could not find that lead.',
  'LEAD_STATUS_REGRESSION': 'Leads move forward only — choose a later stage.',
  'INVALID_LEAD_KEY': 'That lead status is not allowed.',
  'INVALID_STATUS': 'That lead status is not allowed.',
  'INVALID_NAME': 'Enter the lead’s name.',
  'INVALID_EMAIL': 'Enter a valid email address.',
  'INVALID_PHONE': 'Enter a valid phone number.',
  'INVALID_SOURCE': 'Choose a lead source.',
  'INVALID_NOTE': 'Keep the lead note under 500 characters.',
  'LISTING_NOT_FOUND': 'That listing is not one of yours.',
};

const _handoverCodes = {
  'UNAUTHENTICATED': 'Please sign in to manage your handover packet.',
  'AGENT_ACCESS_REQUIRED': 'Only active KSN advisors can manage handover packets.',
  'HANDOVER_NOT_FOUND': 'We could not find that handover packet.',
  'HANDOVER_DOCUMENT_UNAVAILABLE':
      'That document is not available to download yet.',
  'INVALID_DOCUMENT': 'That handover document is not recognised.',
  'INVALID_DETAIL': 'Keep the document detail under 200 characters.',
  'HANDOVER_DOCUMENT_PATH_INVALID':
      'We could not attach that document. Upload it again from this reservation.',
  'HANDOVER_OBJECT_NOT_FOUND':
      'We could not attach that document. Upload it again from this reservation.',
  'HANDOVER_OBJECT_INVALID':
      'We could not attach that document. Upload it again from this reservation.',
  'HANDOVER_UPLOAD_TOO_LARGE': 'That file is larger than the 5 MB upload limit.',
  'HANDOVER_UPLOAD_FAILED':
      'We could not upload that document. Check your connection and try again.',
  'HANDOVER_INCOMPLETE':
      'Upload all five closing documents before sending the handover packet.',
  'INVALID_CHECKIN': 'That check-in setting could not be saved.',
  'INVALID_CHECKLIST': 'That post-closing task could not be saved.',
};

const _agentServicesCodes = {
  'UNAUTHENTICATED': 'Please sign in to manage agent services.',
  'AGENT_ACCESS_REQUIRED':
      'Only active KSN advisors have a services workspace.',
  'ADMIN_REQUIRED': 'Only KSN admins can review this.',
  'VERIFICATION_LOCKED':
      'Your verification is locked while it is under review.',
  'VERIFICATION_INCOMPLETE':
      'Upload all three documents before submitting for review.',
  'VERIFICATION_PATH_NOT_OWNED':
      'We could not attach that document. Upload it again from your account.',
  'VERIFICATION_OBJECT_NOT_FOUND':
      'We could not attach that document. Upload it again from your account.',
  'VERIFICATION_OBJECT_INVALID':
      'We could not attach that document. Upload it again from your account.',
  'VERIFICATION_UPLOAD_TOO_LARGE':
      'That file is larger than the 5 MB upload limit.',
  'VERIFICATION_UPLOAD_FAILED':
      'We could not upload that document. Check your connection and try again.',
  'INVALID_DOCUMENT': 'That document type is not recognised.',
  'INVALID_STATE': 'This item can no longer be changed in its current state.',
  'INVALID_PLAN': 'Choose a valid plan.',
  'INVALID_CYCLE': 'Choose monthly or annual billing.',
  'INVALID_PAYMENT_KIND': 'Choose a payment method.',
  'INVALID_REFERENCE': 'Enter a payment reference between 4 and 64 characters.',
  'INVOICE_NOT_FOUND': 'We could not find that invoice.',
  'INVALID_PACKAGE': 'Choose a valid boost package.',
  'BOOST_ALREADY_ACTIVE': 'This listing already has an active boost.',
  'BOOST_REQUEST_OPEN':
      'This listing already has a payment request awaiting confirmation. Complete or cancel it first.',
  'BOOST_NOT_FOUND': 'We could not find that boost.',
  'INVALID_RESPONSE': 'Choose whether to approve or reject.',
  'LISTING_NOT_FOUND': 'Choose one of your live listings to boost.',
  'AVAILABILITY_DAYS_REQUIRED': 'Choose at least one viewing day.',
  'AVAILABILITY_WINDOWS_REQUIRED': 'Choose at least one time window.',
};

const _agentGrowthCodes = {
  'UNAUTHENTICATED': 'Please sign in to manage agent growth tools.',
  'AGENT_ACCESS_REQUIRED': 'Only active KSN advisors can use growth tools.',
  'INVALID_EVENT': 'That analytics event is not supported.',
  'INVALID_RANGE': 'Choose an analytics range from 1 to 90 days.',
  'INVALID_OPEN': 'Choose whether co-broke is open or paused.',
  'COBROKE_UNAVAILABLE':
      'Co-broke can be changed only for live or paused listings.',
  'LISTING_NOT_FOUND': 'We could not find that listing.',
};

const _agentApplicationCodes = {
  'UNAUTHENTICATED': 'Please sign in to continue.',
  'APPLICATION_PENDING': 'Your application is already under review.',
  'ALREADY_AGENT': 'Your account already has agent access.',
  'APPLICATION_LOCKED':
      'This account cannot submit a new application. Contact the KSN review team.',
  'INVALID_NAME': 'Enter your full legal name.',
  'INVALID_PHONE': 'Enter a reachable mobile number.',
  'INVALID_SERVICE_AREA': 'Tell us where you work.',
  'INVALID_AGENCY': 'Keep the agency or brokerage name under 160 characters.',
  'INVALID_LICENSE':
      'Keep the licence or accreditation number under 80 characters.',
  'INVALID_EXPERIENCE': 'Years of experience must be between 0 and 80.',
  'INVALID_SPECIALTIES': 'Choose at least one valid property specialty.',
  'INVALID_MOTIVATION': 'Write a little more about why you want to join KSN.',
  'SELF_REVIEW_FORBIDDEN':
      'You do not have permission to review this application.',
  'FORBIDDEN': 'You do not have permission to review this application.',
  'APPLICATION_NOT_FOUND':
      'This application no longer exists. Refresh the list.',
  'INVALID_ACTION': 'That review action is not supported.',
  'NOTE_REQUIRED':
      'Add a short note (at least 5 characters) for this decision.',
  'NOTE_TOO_LONG': 'Keep the review note under 2,000 characters.',
  'INVALID_STATE': 'This application changed state. Refresh and try again.',
  'PROFILE_NOT_FOUND': 'We could not find the applicant profile.',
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

String offerErrorMessage(Object error) => _mapCodes(
  _rawMessage(error),
  _offerCodes,
  'Something went wrong with your offer. Please try again.',
);

String reservationErrorMessage(Object error) => _mapCodes(
  _rawMessage(error),
  _reservationCodes,
  'Something went wrong with your reservation. Please try again.',
);

String handoverErrorMessage(Object error) => _mapCodes(
  _rawMessage(error),
  _handoverCodes,
  'Something went wrong with your handover packet. Please try again.',
);

String agentListingErrorMessage(Object error) => _mapCodes(
  _rawMessage(error),
  _agentListingCodes,
  'Something went wrong with your listing. Please try again.',
);

String leadErrorMessage(Object error) => _mapCodes(
  _rawMessage(error),
  _leadCodes,
  'Something went wrong with that lead. Please try again.',
);

String agentServicesErrorMessage(Object error) => _mapCodes(
  _rawMessage(error),
  _agentServicesCodes,
  'Something went wrong with agent services. Please try again.',
);

String growthErrorMessage(Object error) => _mapCodes(
  _rawMessage(error),
  _agentGrowthCodes,
  'Something went wrong with your growth tools. Please try again.',
);

String agentApplicationErrorMessage(Object error) => _mapCodes(
  _rawMessage(error),
  _agentApplicationCodes,
  'Something went wrong. Please try again.',
);

String repositoryErrorMessage(
  Object? error, [
  String fallback =
      'Something went wrong. Please check your connection and try again.',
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
