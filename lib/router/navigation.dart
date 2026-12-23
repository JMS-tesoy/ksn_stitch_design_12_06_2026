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
