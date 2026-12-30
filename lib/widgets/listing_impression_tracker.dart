import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/providers.dart';

/// Records one `impression` per visible listing card for signed-in non-owners.
/// Tracking failures stay silent so browsing is never blocked.
class ListingImpressionTracker extends ConsumerStatefulWidget {
  const ListingImpressionTracker({
    super.key,
    required this.listingId,
    required this.agentId,
    required this.child,
    this.active = true,
  });

  final String listingId, agentId;
  final Widget child;
  final bool active;

  @override
  ConsumerState<ListingImpressionTracker> createState() =>
      _ListingImpressionTrackerState();
}

class _ListingImpressionTrackerState
    extends ConsumerState<ListingImpressionTracker> {
  bool _sent = false;

  @override
  void didUpdateWidget(covariant ListingImpressionTracker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.listingId != widget.listingId ||
        oldWidget.active != widget.active) {
      _sent = false;
    }
  }

  Future<void> _send() async {
    try {
      await ref
          .read(agentGrowthRepositoryProvider)
          .trackEvent(widget.listingId, 'impression');
    } catch (_) {}
  }

  void _schedule() {
    if (_sent || !widget.active) return;
    final userId = ref.read(authUserIdProvider);
    if (userId == null || userId == widget.agentId) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _sent || !widget.active) return;
      final current = ref.read(authUserIdProvider);
      if (current == null || current == widget.agentId) return;
      _sent = true;
      unawaited(_send());
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(authUserIdProvider);
    _schedule();
    return widget.child;
  }
}
