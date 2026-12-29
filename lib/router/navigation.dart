import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../models/models.dart';
import '../state/providers.dart';

const kBuyerHome = '/buyer/home';
const kAgentHome = '/agent/dashboard';
const kAuthRoute = '/auth';
const kLoginRoute = '/auth?mode=login';

/// Where the signed-in role lands; also the target of the auth → home handoff.
String homeFor(UserRole role) =>
    role == UserRole.agent ? kAgentHome : kBuyerHome;

/// Signed-in role without subscribing to changes; defaults to buyer when no
/// ProviderScope is above [context] (isolated widget tests).
UserRole roleOf(BuildContext context) {
  try {
    return ProviderScope.containerOf(context, listen: false).read(roleProvider);
  } on Object {
    return UserRole.buyer;
  }
}

/// Maps a stored notification href (the web app's route vocabulary) to a
/// Flutter route. Non-local URLs and paths with no Flutter destination return
/// null so a notification tap only ever pushes a known route.
String? notificationRoute(String? href) {
  final raw = href?.trim() ?? '';
  if (raw.isEmpty || !raw.startsWith('/') || raw.startsWith('//')) return null;
  final uri = Uri.tryParse(raw);
  if (uri == null || uri.hasScheme || uri.hasAuthority) return null;
  final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  if (segments.isEmpty) return null;

  String target(String path) => uri.hasQuery
      ? Uri(path: path, queryParameters: uri.queryParametersAll).toString()
      : path;

  final head = segments.first;
  final rest = segments.skip(1).toList();
  switch (head) {
    case 'offers':
      if (rest.isEmpty) return '/buyer/offers';
      if (rest.length == 1) return target('/buyer/offers/${rest.first}');
      return null;
    case 'reservations':
      if (rest.isEmpty) return '/buyer/reservations';
      if (rest.length == 1) return target('/buyer/reservations/${rest.first}');
      return null;
    case 'visits':
      return rest.isEmpty ? '/profile/visits' : null;
    case 'become-agent':
      return rest.isEmpty ? '/become-agent' : null;
    case 'messages':
      return rest.isEmpty ? target('/messages') : null;
    case 'compare':
      return rest.isEmpty ? '/compare-lots' : null;
    case 'agent':
      if (rest.isEmpty) return '/agent/dashboard';
      switch (rest.first) {
        case 'dashboard':
          return rest.length == 1 ? '/agent/dashboard' : null;
        case 'leads':
          return rest.length == 1 ? '/agent/leads' : null;
        case 'verification':
          return rest.length == 1 ? '/agent/verification' : null;
        case 'listings':
          return rest.length == 1 ? '/agent/listings' : null;
        case 'billing':
          return rest.length == 1 ? '/agent/billing' : null;
        case 'profile':
          return rest.length == 1 ? '/agent/profile' : null;
        case 'visits':
          return rest.length == 1 ? '/agent/visits' : null;
        case 'offers':
          return rest.length == 1 ? '/agent/offers' : null;
        case 'reservations':
          return rest.length == 1 ? '/agent/reservations' : null;
        case 'messages':
          return rest.length == 1 ? target('/agent/inbox') : null;
        case 'inbox':
          return rest.length == 1 ? target('/agent/inbox') : null;
      }
      return null;
  }
  return null;
}

/// Back action shared by headers and close/dismiss handlers. A screen opened as
/// the first route (deep link, --route or process restore) has nothing to pop,
/// and `context.pop()` throws there, so fall back to the role's home shell (or
/// an explicit [fallback]).
void ksnPop(BuildContext context, {String? fallback}) {
  final router = GoRouter.of(context);
  if (router.canPop()) {
    router.pop();
    return;
  }
  router.go(fallback ?? homeFor(roleOf(context)));
}
