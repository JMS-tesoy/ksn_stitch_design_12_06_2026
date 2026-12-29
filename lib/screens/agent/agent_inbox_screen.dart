import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/auth_controller.dart';
import '../../auth/auth_models.dart';
import '../../data/repositories/repo_errors.dart';
import '../../models/listing.dart';
import '../../state/agent_listings_providers.dart';
import '../../state/listings_providers.dart';
import '../../state/messages_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_widgets.dart';

const _monthsShort = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _threadStamp(String iso) {
  final when = DateTime.tryParse(iso)?.toLocal();
  if (when == null) return '';
  final minutes = DateTime.now().difference(when).inMinutes;
  if (minutes < 1) return 'Now';
  if (minutes < 60) return '${minutes}m';
  if (minutes < 60 * 24) return '${(minutes / 60).round()}h';
  if (minutes < 60 * 24 * 7) return '${(minutes / (60 * 24)).round()}d';
  return '${_monthsShort[when.month - 1]} ${when.day}';
}

String _timeLabel(String iso) {
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return '';
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final ap = d.hour >= 12 ? 'PM' : 'AM';
  final hm = '$h:${d.minute.toString().padLeft(2, '0')} $ap';
  final now = DateTime.now();
  return DateUtils.isSameDay(d, now)
      ? hm
      : '${_monthsShort[d.month - 1]} ${d.day} · $hm';
}

class AgentInboxScreen extends ConsumerStatefulWidget {
  const AgentInboxScreen({super.key, this.initialThreadId});
  final String? initialThreadId;

  @override
  ConsumerState<AgentInboxScreen> createState() => _AgentInboxScreenState();
}

class _AgentInboxScreenState extends ConsumerState<AgentInboxScreen> {
  final _c = TextEditingController();
  final _scroll = ScrollController();
  late String? _selectedId = widget.initialThreadId;
  bool _sending = false;
  int _lastCount = -1;

  @override
  void dispose() {
    _c.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Listing? _listingFor(String listingId) {
    final catalog = ref.watch(listingsProvider).valueOrNull ?? const <Listing>[];
    for (final l in catalog) {
      if (l.id == listingId) return l;
    }
    final mine =
        ref.watch(agentListingsProvider).valueOrNull ?? const <Listing>[];
    for (final l in mine) {
      if (l.id == listingId) return l;
    }
    return null;
  }

  void _openThread(InquiryThread t) {
    setState(() {
      _selectedId = t.id;
      _c.clear();
      _lastCount = -1;
    });
  }

  void _closeThread() => setState(() {
    _selectedId = null;
    _c.clear();
    _lastCount = -1;
  });

  Future<void> _send(InquiryThread thread) async {
    if (_sending) return;
    final body = _c.text.trim();
    if (body.isEmpty) return;
    if (body.characters.length > 600) {
      showKsnToast(context, 'Messages are limited to 600 characters.');
      return;
    }
    setState(() => _sending = true);
    try {
      await ref
          .read(messagesProvider.notifier)
          .sendMessage(threadId: thread.id, body: body);
      _c.clear();
      if (mounted) {
        showKsnToast(context, 'Reply sent. The buyer has been notified in KSN.');
      }
    } on KsnActionException catch (e) {
      if (mounted) showKsnToast(context, e.message);
    } catch (_) {
      if (mounted) {
        showKsnToast(context, 'Unable to send your reply. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final async = ref.watch(messagesProvider);
    final threads = [...ref.watch(agentThreadsProvider)]
      ..sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
    final unread = threads.fold<int>(0, (sum, t) => sum + t.advisorUnread);
    InquiryThread? selected;
    for (final t in threads) {
      if (t.id == _selectedId) selected = t;
    }
    if (selected != null && selected.advisorUnread > 0) {
      final id = selected.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(messagesProvider.notifier).markRead(id, advisor: true);
        }
      });
    }
    final messageCount = selected?.messages.length ?? 0;
    if (selected != null && messageCount != _lastCount) {
      _lastCount = messageCount;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        }
      });
    }

    return Scaffold(
      backgroundColor: KsnColors.surface,
      body: SafeArea(
        child: Column(
          children: [
            KsnHeader(
              title: 'Inquiries',
              subtitle: threads.isEmpty
                  ? 'Buyer conversations'
                  : unread > 0
                  ? '$unread unread'
                  : '${threads.length} ${threads.length == 1 ? 'thread' : 'threads'}',
            ),
            const KsnDivider(),
            Expanded(
              child: !auth.isSignedIn
                  ? const KsnEmptyView(
                      message: 'Sign in to view your inquiries.',
                      icon: Icons.chat_bubble_outline,
                    )
                  : async.isLoading && threads.isEmpty
                  ? const KsnLoading(label: 'Loading inquiries…')
                  : async.hasError && threads.isEmpty
                  ? KsnErrorView(
                      message: repositoryErrorMessage(
                        async.error,
                        'Unable to load your inquiries. Check your connection and try again.',
                      ),
                      onRetry: () =>
                          ref.read(messagesProvider.notifier).refresh(),
                    )
                  : threads.isEmpty
                  ? const KsnEmptyView(
                      message:
                          'The inbox is quiet. When a buyer sends an inquiry about a parcel, the thread will appear here so you can reply.',
                      icon: Icons.inbox_outlined,
                    )
                  : selected == null
                  ? _threadList(threads)
                  : _threadPane(selected),
            ),
          ],
        ),
      ),
    );
  }

  Widget _threadList(List<InquiryThread> threads) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
    children: [
      for (final t in threads) _threadRow(t),
      const SizedBox(height: 12),
      Text(
        'Only inquiries for your listings appear here. Replies are saved to the conversation and trigger a KSN notification for the buyer.',
        style: KsnText.labelSm.variant,
      ),
    ],
  );

  Widget _threadRow(InquiryThread t) {
    final listing = _listingFor(t.listingId);
    final last = t.lastMessage;
    final buyer = t.buyerName.trim().isEmpty ? 'Buyer' : t.buyerName;
    final preview = last == null
        ? 'No messages yet.'
        : '${last.fromAdvisor ? 'You: ' : ''}${last.body}';
    final unread = t.advisorUnread;
    return InkWell(
      key: ValueKey('inbox-thread-${t.id}'),
      onTap: () => _openThread(t),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: const BoxDecoration(
                color: KsnColors.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.chat_bubble_outline,
                size: 18,
                color: KsnColors.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(
                          buyer,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: KsnText.bodyMd.weight(FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _threadStamp(t.lastMessageAt),
                        style: KsnText.labelSm.variant.weight(FontWeight.w600),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    (listing?.title ?? 'Listing').toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KsnText.labelSm.variant.weight(FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    preview,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: unread > 0
                        ? KsnText.labelMd.variant.weight(FontWeight.w500)
                        : KsnText.labelMd.variant,
                  ),
                ],
              ),
            ),
            if (unread > 0) ...[
              const SizedBox(width: 8),
              Semantics(
                label: '$unread unread',
                child: Container(
                  constraints: const BoxConstraints(minWidth: 18),
                  height: 18,
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  decoration: BoxDecoration(
                    color: KsnColors.tertiary,
                    borderRadius: BorderRadius.circular(KsnRadius.full),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '$unread',
                    style: KsnText.labelSm.colored(Colors.white).weight(
                      FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _threadPane(InquiryThread t) {
    final lot = _listingFor(t.listingId);
    final buyer = t.buyerName.trim().isEmpty ? 'Buyer' : t.buyerName;
    final len = _c.text.characters.length;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
          child: Row(
            children: [
              Semantics(
                button: true,
                label: 'Back to all inquiries',
                child: InkWell(
                  key: const ValueKey('inbox-back-to-list'),
                  customBorder: const CircleBorder(),
                  onTap: _closeThread,
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: KsnColors.outlineVariant),
                    ),
                    child: const Icon(Icons.arrow_back, size: 17),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              KsnAvatar(
                initials: getInitials(buyer),
                size: 36,
                bg: KsnColors.primaryContainer,
                fg: KsnColors.onPrimaryContainer,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      buyer,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KsnText.labelLg.weight(FontWeight.w700),
                    ),
                    Text('Buyer inquiry', style: KsnText.labelSm.variant),
                  ],
                ),
              ),
              if (lot != null) ...[
                const SizedBox(width: 8),
                InkWell(
                  onTap: () => context.push('/property/${lot.id}'),
                  borderRadius: BorderRadius.circular(KsnRadius.full),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(KsnRadius.full),
                      border: Border.all(color: KsnColors.outlineVariant),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'View parcel',
                          style: KsnText.labelSm.colored(KsnColors.primary),
                        ),
                        const SizedBox(width: 3),
                        const Icon(
                          Icons.arrow_outward,
                          size: 13,
                          color: KsnColors.primary,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const KsnDivider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: lot == null
              ? KsnCard(
                  color: KsnColors.surfaceLow,
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.landscape_outlined,
                        color: KsnColors.onSurfaceVariant,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'This listing is no longer available.',
                          style: KsnText.labelMd.variant,
                        ),
                      ),
                    ],
                  ),
                )
              : KsnCard(
                  color: KsnColors.surfaceLow,
                  padding: const EdgeInsets.all(8),
                  onTap: () => context.push('/property/${lot.id}'),
                  child: Row(
                    children: [
                      KsnImage(
                        lot.cover,
                        radius: KsnRadius.md,
                        width: 56,
                        height: 44,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              lot.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: KsnText.labelLg.weight(FontWeight.w700),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${lot.locationLine} · ${listingPrice(lot)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: KsnText.labelSm.variant,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        lot.id,
                        style: KsnText.labelSm
                            .colored(KsnColors.primary)
                            .weight(FontWeight.w600),
                      ),
                    ],
                  ),
                ),
        ),
        const KsnDivider(),
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            children: t.messages.isEmpty
                ? const [
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: KsnEmptyView(
                        message: 'No messages yet.',
                        icon: Icons.chat_bubble_outline,
                      ),
                    ),
                  ]
                : [
                    for (final m in t.messages)
                      _bubble(
                        m.body,
                        m.fromAdvisor,
                        buyer,
                        _timeLabel(m.sentAt),
                      ),
                  ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            children: [
              const KsnDivider(),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _c,
                      onSubmitted: (_) => _send(t),
                      onChanged: (_) => setState(() {}),
                      inputFormatters: [
                        LengthLimitingTextInputFormatter(600),
                      ],
                      minLines: 1,
                      maxLines: 4,
                      style: KsnText.bodyMd,
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        hintText: 'Reply to $buyer…',
                        fillColor: KsnColors.surfaceLow,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(KsnRadius.full),
                          borderSide: const BorderSide(
                            color: KsnColors.outlineVariant,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(KsnRadius.full),
                          borderSide: const BorderSide(
                            color: KsnColors.outlineVariant,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(KsnRadius.full),
                          borderSide: const BorderSide(
                            color: KsnColors.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Semantics(
                    button: true,
                    label: 'Send reply',
                    child: GestureDetector(
                      key: const ValueKey('inbox-send'),
                      onTap: _sending || _c.text.trim().isEmpty
                          ? null
                          : () => _send(t),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: _sending || _c.text.trim().isEmpty
                              ? KsnColors.outlineVariant
                              : KsnColors.primary,
                          shape: BoxShape.circle,
                        ),
                        child: _sending
                            ? const Padding(
                                padding: EdgeInsets.all(10),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(
                                Icons.send,
                                size: 17,
                                color: Colors.white,
                              ),
                      ),
                    ),
                  ),
                ],
              ),
              if (len > 0) ...[
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    '$len / 600',
                    style: KsnText.labelSm.colored(KsnColors.outline),
                  ),
                ),
              ],
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Replies are saved to the conversation and notify the buyer in KSN.',
                  style: KsnText.labelSm.variant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _bubble(String text, bool mine, String otherName, String time) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          mainAxisAlignment: mine
              ? MainAxisAlignment.end
              : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (!mine) ...[
              KsnAvatar(
                initials: getInitials(otherName),
                size: 28,
                bg: KsnColors.primaryContainer,
                fg: KsnColors.onPrimaryContainer,
              ),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Column(
                crossAxisAlignment: mine
                    ? CrossAxisAlignment.end
                    : CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: mine
                          ? KsnColors.primary
                          : KsnColors.surfaceContainer,
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(KsnRadius.lg),
                        topRight: const Radius.circular(KsnRadius.lg),
                        bottomLeft: Radius.circular(mine ? KsnRadius.lg : 4),
                        bottomRight: Radius.circular(mine ? 4 : KsnRadius.lg),
                      ),
                    ),
                    child: Text(
                      text,
                      style: KsnText.bodyMd.colored(
                        mine ? Colors.white : KsnColors.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(time, style: KsnText.labelSm.colored(KsnColors.outline)),
                ],
              ),
            ),
          ],
        ),
      );
}
