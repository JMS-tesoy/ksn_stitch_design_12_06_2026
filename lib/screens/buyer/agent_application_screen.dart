import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../auth/auth_controller.dart';
import '../../auth/auth_models.dart';
import '../../auth/auth_policy.dart';
import '../../data/repositories/repo_errors.dart';
import '../../models/agent_application.dart';
import '../../router/navigation.dart';
import '../../state/agent_application_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_widgets.dart';

({Color bg, Color fg, IconData icon}) _statusStyle(String status) =>
    switch (status) {
      'pending' => (
        bg: KsnColors.secondaryContainer,
        fg: KsnColors.onSecondaryContainer,
        icon: Icons.schedule_outlined,
      ),
      'active' => (
        bg: KsnColors.primaryContainer,
        fg: KsnColors.onPrimaryContainer,
        icon: Icons.verified_outlined,
      ),
      'suspended' => (
        bg: KsnColors.warmSand.withValues(alpha: .25),
        fg: KsnColors.onSurface,
        icon: Icons.gpp_maybe_outlined,
      ),
      _ => (
        bg: KsnColors.errorContainer,
        fg: KsnColors.onErrorContainer,
        icon: Icons.gpp_maybe_outlined,
      ),
    };

class AgentApplicationScreen extends ConsumerWidget {
  const AgentApplicationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final profile = auth.profile;
    final async = ref.watch(agentApplicationProvider);
    final application = async.valueOrNull;
    final status = application?.status;
    final meta = agentApplicationStatusMeta(status);

    final String heading;
    final String description;
    if (status != null && meta != null) {
      heading = kAgentApplicationHeadings[status] ?? meta.label;
      description = meta.description;
    } else {
      heading = 'Build your practice on solid ground.';
      description =
          'Tell us about your land experience and the areas you serve. A KSN administrator reviews every application before workspace access is activated.';
    }

    Widget body;
    if (!auth.isSignedIn) {
      final redirect = Uri.encodeQueryComponent('/become-agent');
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Column(
          children: [
            const KsnEmptyView(
              message: 'Sign in to apply to become a KSN advisor.',
              icon: Icons.lock_outline,
            ),
            const SizedBox(height: 12),
            KsnButton(
              label: 'Sign in',
              onPressed: () => context.push('$kLoginRoute&redirect=$redirect'),
            ),
          ],
        ),
      );
    } else if (async.isLoading && !async.hasValue) {
      body = const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: KsnLoading(label: 'Loading your application…'),
      );
    } else if (async.hasError && !async.hasValue) {
      body = _LoadErrorCard(
        message: agentApplicationErrorMessage(async.error!),
        onRetry: () => ref.read(agentApplicationProvider.notifier).refresh(),
      );
    } else {
      final app = application;
      final canApply = app == null || app.status == 'rejected';
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (app != null) ...[
            _StatusCard(application: app),
            const SizedBox(height: 16),
          ],
          if (canApply) ...[
            _ApplicationForm(
              key: ValueKey(
                '${app?.id ?? 'new'}:${app?.updatedAt ?? ''}:${app?.status ?? 'none'}',
              ),
              profile: profile,
              prior: app,
            ),
            const SizedBox(height: 16),
          ],
          if (app != null) ...[
            _RecordCard(application: app),
            const SizedBox(height: 16),
          ],
          const _HowReviewWorksCard(),
        ],
      );
    }

    final style = status == null ? null : _statusStyle(status);
    return KsnPage(
      title: 'Become an agent',
      subtitle: meta?.label ?? 'Advisor applications',
      onBack: () => ksnPop(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'ADVISOR APPLICATIONS',
                style: KsnText.labelSm.variant.weight(FontWeight.w700),
              ),
              if (meta != null && style != null)
                KsnPill(
                  meta.label,
                  bg: style.bg,
                  fg: style.fg,
                  icon: style.icon,
                  wrapLabel: true,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(heading, style: KsnText.headlineMd),
          const SizedBox(height: 8),
          Text(description, style: KsnText.bodyMd.variant),
          const SizedBox(height: 20),
          body,
        ],
      ),
    );
  }
}

class _LoadErrorCard extends StatelessWidget {
  const _LoadErrorCard({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => KsnCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: const BoxDecoration(
            color: KsnColors.errorContainer,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.gpp_maybe_outlined,
            size: 22,
            color: KsnColors.onErrorContainer,
          ),
        ),
        const SizedBox(height: 12),
        Text('We couldn’t load your application.', style: KsnText.headlineSm),
        const SizedBox(height: 6),
        Text(message, style: KsnText.bodyMd.variant),
        const SizedBox(height: 14),
        KsnButton(
          label: 'Try again',
          style: KsnButtonStyle.outlined,
          icon: Icons.refresh,
          height: 44,
          onPressed: onRetry,
        ),
      ],
    ),
  );
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.application});
  final AgentApplication application;

  String get _description {
    final app = application;
    if (app.status == 'pending') {
      final stamp = formatApplicationTimestamp(app.submittedAt);
      return 'Submitted $stamp. You will be notified when an administrator completes the review.';
    }
    if (app.status == 'active') {
      return 'Your advisor account is approved and active. Use the workspace to manage inquiries, visits, and your parcel portfolio.';
    }
    final note = app.decisionNote.trim();
    if (note.isNotEmpty) return note;
    return agentApplicationStatusMeta(app.status)?.description ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final app = application;
    final meta = agentApplicationStatusMeta(app.status);
    if (meta == null) return const SizedBox.shrink();
    final style = _statusStyle(app.status);
    final note = app.decisionNote.trim();
    return KsnCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: style.bg,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(style.icon, size: 22, color: style.fg),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'APPLICATION STATUS',
                      style: KsnText.labelSm.variant.weight(FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(meta.label, style: KsnText.headlineSm),
                    const SizedBox(height: 6),
                    Text(_description, style: KsnText.bodyMd.variant),
                  ],
                ),
              ),
            ],
          ),
          if (app.status == 'active') ...[
            const SizedBox(height: 14),
            KsnButton(
              label: 'Open agent workspace',
              trailingIcon: Icons.arrow_forward,
              onPressed: () => context.go('/agent/dashboard'),
            ),
          ],
          if (app.status != 'pending' &&
              app.status != 'rejected' &&
              note.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: KsnColors.surfaceContainer,
                borderRadius: BorderRadius.circular(KsnRadius.md),
              ),
              child: Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(
                      text: 'Reviewer note: ',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    TextSpan(text: note),
                  ],
                ),
                style: KsnText.labelMd.variant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({required this.application});
  final AgentApplication application;

  @override
  Widget build(BuildContext context) {
    final app = application;
    final years = app.experienceYears;
    return KsnCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SUBMITTED DETAILS',
                  style: KsnText.labelSm.variant.weight(FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text('Your application record', style: KsnText.headlineSm),
              ],
            ),
          ),
          const KsnDivider(),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _DetailTile(
                  icon: Icons.person_outline,
                  label: 'Full name',
                  value: app.fullName,
                ),
                const SizedBox(height: 8),
                _DetailTile(
                  icon: Icons.mail_outline,
                  label: 'Email',
                  value: app.email,
                ),
                const SizedBox(height: 8),
                _DetailTile(
                  icon: Icons.phone_outlined,
                  label: 'Mobile',
                  value: app.phone,
                ),
                const SizedBox(height: 8),
                _DetailTile(
                  icon: Icons.place_outlined,
                  label: 'Service area',
                  value: app.serviceArea,
                ),
                const SizedBox(height: 8),
                _DetailTile(
                  icon: Icons.business_outlined,
                  label: 'Agency or brokerage',
                  value: app.agencyName,
                ),
                const SizedBox(height: 8),
                _DetailTile(
                  icon: Icons.verified_user_outlined,
                  label: 'Licence or accreditation',
                  value: app.licenseNumber,
                ),
                const SizedBox(height: 8),
                _DetailTile(
                  icon: Icons.work_outline,
                  label: 'Experience',
                  value: '$years ${years == 1 ? 'year' : 'years'}',
                ),
                const SizedBox(height: 8),
                _DetailTile(
                  icon: Icons.verified_outlined,
                  label: 'Specialties',
                  value: app.specialties.join(', '),
                ),
                const SizedBox(height: 8),
                _DetailTile(
                  icon: Icons.description_outlined,
                  label: 'Motivation',
                  value: app.motivation,
                ),
              ],
            ),
          ),
          if (app.events.isNotEmpty) ...[
            const KsnDivider(),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'APPLICATION HISTORY',
                    style: KsnText.labelSm.variant.weight(FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  for (var i = 0; i < app.events.length; i++) ...[
                    if (i > 0) const SizedBox(height: 12),
                    _EventRow(event: app.events[i]),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DetailTile extends StatelessWidget {
  const _DetailTile({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label, value;

  @override
  Widget build(BuildContext context) {
    final missing = value.trim().isEmpty;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: KsnColors.surfaceLow,
        borderRadius: BorderRadius.circular(KsnRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: KsnColors.onSurfaceVariant),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label.toUpperCase(),
                  style: KsnText.labelSm.variant.weight(FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            missing ? 'Not provided' : value,
            style: missing
                ? KsnText.bodyMd.variant
                : KsnText.bodyMd.weight(FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.event});
  final AgentApplicationEvent event;

  @override
  Widget build(BuildContext context) {
    final note = event.note.trim();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 8,
          height: 8,
          margin: const EdgeInsets.only(top: 6),
          decoration: const BoxDecoration(
            color: KsnColors.primary,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(event.label, style: KsnText.labelLg.weight(FontWeight.w700)),
              const SizedBox(height: 2),
              Text(
                formatApplicationTimestamp(event.createdAt),
                style: KsnText.labelSm.variant,
              ),
              if (note.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(note, style: KsnText.labelMd.variant),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ApplicationForm extends ConsumerStatefulWidget {
  const _ApplicationForm({super.key, required this.profile, this.prior});
  final KsnProfile? profile;
  final AgentApplication? prior;

  @override
  ConsumerState<_ApplicationForm> createState() => _ApplicationFormState();
}

class _ApplicationFormState extends ConsumerState<_ApplicationForm> {
  late final TextEditingController _fullName;
  late final TextEditingController _email;
  late final TextEditingController _phone;
  late final TextEditingController _serviceArea;
  late final TextEditingController _agency;
  late final TextEditingController _license;
  late final TextEditingController _experience;
  late final TextEditingController _motivation;
  late Set<String> _specialties;
  bool _consent = false;
  bool _submitting = false;
  String? _error;

  bool get _isReapply => widget.prior?.status == 'rejected';

  @override
  void initState() {
    super.initState();
    final prior = widget.prior;
    final profile = widget.profile;
    _fullName = TextEditingController(
      text: prior?.fullName ?? profile?.name ?? '',
    );
    _email = TextEditingController(text: prior?.email ?? profile?.email ?? '');
    _phone = TextEditingController(text: prior?.phone ?? profile?.phone ?? '');
    _serviceArea = TextEditingController(
      text: prior?.serviceArea ?? profile?.location ?? '',
    );
    _agency = TextEditingController(text: prior?.agencyName ?? '');
    _license = TextEditingController(text: prior?.licenseNumber ?? '');
    _experience = TextEditingController(text: '${prior?.experienceYears ?? 0}');
    _motivation = TextEditingController(text: prior?.motivation ?? '');
    _specialties = prior == null ? <String>{} : {...prior.specialties};
  }

  @override
  void dispose() {
    _fullName.dispose();
    _email.dispose();
    _phone.dispose();
    _serviceArea.dispose();
    _agency.dispose();
    _license.dispose();
    _experience.dispose();
    _motivation.dispose();
    super.dispose();
  }

  void _toggleSpecialty(String option) {
    setState(() {
      if (_specialties.contains(option)) {
        _specialties.remove(option);
      } else {
        _specialties.add(option);
      }
    });
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final reapply = _isReapply;
    final name = _fullName.text.trim();
    if (name.length < 2) {
      setState(() => _error = 'Enter your full legal name.');
      return;
    }
    final phoneProblem = phoneError(_phone.text);
    if (phoneProblem != null) {
      setState(() => _error = phoneProblem);
      return;
    }
    final area = _serviceArea.text.trim();
    if (area.length < 2) {
      setState(() => _error = 'Tell us where you work.');
      return;
    }
    final years = int.tryParse(_experience.text.trim());
    if (years == null || years < 0 || years > 80) {
      setState(
        () => _error =
            'Years of experience must be a whole number between 0 and 80.',
      );
      return;
    }
    if (_specialties.isEmpty) {
      setState(() => _error = 'Choose at least one property specialty.');
      return;
    }
    final motivation = _motivation.text.trim();
    if (motivation.length < 20) {
      setState(
        () => _error =
            'Write at least 20 characters about why you want to join KSN.',
      );
      return;
    }
    if (!_consent) {
      setState(
        () => _error =
            'Confirm that these details are accurate before submitting.',
      );
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await ref
          .read(agentApplicationProvider.notifier)
          .submit(
            fullName: name,
            phone: normalizePhone(_phone.text) ?? _phone.text.trim(),
            serviceArea: area,
            agencyName: _agency.text.trim(),
            licenseNumber: _license.text.trim(),
            experienceYears: years,
            specialties: _specialties.toList(),
            motivation: motivation,
          );
      if (!mounted) return;
      showKsnToast(
        context,
        reapply
            ? 'Application resubmitted. The review team will take another look.'
            : 'Application submitted. A KSN administrator will review it.',
      );
    } on KsnActionException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Something went wrong. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reapply = _isReapply;
    final note = widget.prior?.decisionNote.trim() ?? '';
    final motivationLen = _motivation.text.trim().length;
    return KsnCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            reapply ? 'REAPPLY AFTER CHANGES' : 'ADVISOR APPLICATION',
            style: KsnText.labelSm.variant.weight(FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            reapply ? 'Update your details' : 'Tell us about your practice',
            style: KsnText.headlineSm,
          ),
          const SizedBox(height: 6),
          Text(
            reapply
                ? 'Use the reviewer note above and your previous answers below to prepare a stronger application.'
                : 'All fields are required unless marked optional. We use this to review your fit for the KSN advisor workspace.',
            style: KsnText.bodyMd.variant,
          ),
          if (reapply && note.isNotEmpty) ...[
            const SizedBox(height: 12),
            KsnNotice(
              tone: KsnNoticeTone.error,
              message: 'Reviewer feedback: $note',
            ),
          ],
          const SizedBox(height: 16),
          KsnTextField(
            key: const ValueKey('agent-app-full-name'),
            label: 'Full legal name',
            icon: Icons.person_outline,
            controller: _fullName,
            inputFormatters: [LengthLimitingTextInputFormatter(120)],
          ),
          const SizedBox(height: 14),
          KsnTextField(
            key: const ValueKey('agent-app-email'),
            label: 'Account email',
            icon: Icons.mail_outline,
            controller: _email,
            readOnly: true,
          ),
          const SizedBox(height: 14),
          KsnTextField(
            key: const ValueKey('agent-app-phone'),
            label: 'Mobile number',
            hint: phoneHint,
            icon: Icons.phone_outlined,
            controller: _phone,
            keyboardType: TextInputType.phone,
            inputFormatters: [LengthLimitingTextInputFormatter(40)],
          ),
          const SizedBox(height: 14),
          KsnTextField(
            key: const ValueKey('agent-app-service-area'),
            label: 'Service area',
            hint: 'City, province or island',
            icon: Icons.place_outlined,
            controller: _serviceArea,
            inputFormatters: [LengthLimitingTextInputFormatter(160)],
          ),
          const SizedBox(height: 14),
          KsnTextField(
            key: const ValueKey('agent-app-agency'),
            label: 'Agency or brokerage (optional)',
            hint: 'Independent or firm name',
            icon: Icons.business_outlined,
            controller: _agency,
            inputFormatters: [LengthLimitingTextInputFormatter(160)],
          ),
          const SizedBox(height: 14),
          KsnTextField(
            key: const ValueKey('agent-app-license'),
            label: 'Licence or accreditation no. (optional)',
            hint: 'PRC licence or broker accreditation',
            icon: Icons.verified_user_outlined,
            controller: _license,
            inputFormatters: [LengthLimitingTextInputFormatter(80)],
          ),
          const SizedBox(height: 14),
          KsnTextField(
            key: const ValueKey('agent-app-experience'),
            label: 'Years of land or property experience',
            icon: Icons.work_outline,
            controller: _experience,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
          ),
          const SizedBox(height: 18),
          Text('Property specialties', style: KsnText.labelMd.variant),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final option in kAgentSpecialtyOptions)
                KsnChip(
                  option,
                  key: ValueKey('agent-app-specialty-$option'),
                  compact: true,
                  wrapLabel: true,
                  selected: _specialties.contains(option),
                  onTap: () => _toggleSpecialty(option),
                ),
            ],
          ),
          const SizedBox(height: 18),
          KsnTextField(
            key: const ValueKey('agent-app-motivation'),
            label: 'Why do you want to join KSN?',
            hint:
                'Describe your experience with land, the clients you serve, and how you work with buyers.',
            controller: _motivation,
            maxLines: 5,
            inputFormatters: [LengthLimitingTextInputFormatter(2000)],
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '$motivationLen / 2000 characters',
              style: KsnText.labelSm.colored(KsnColors.outline),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: KsnColors.surfaceLow,
              borderRadius: BorderRadius.circular(KsnRadius.md),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Checkbox(
                  key: const ValueKey('agent-app-consent'),
                  value: _consent,
                  activeColor: KsnColors.primary,
                  onChanged: (value) =>
                      setState(() => _consent = value ?? false),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(
                      top: 12,
                      right: 12,
                      bottom: 12,
                    ),
                    child: GestureDetector(
                      onTap: () => setState(() => _consent = !_consent),
                      child: Text(
                        'I confirm these details are accurate and understand a KSN administrator will review them before any agent workspace access is activated.',
                        style: KsnText.labelMd.variant,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            KsnNotice(tone: KsnNoticeTone.error, message: _error!),
          ],
          const SizedBox(height: 16),
          KsnButton(
            label: _submitting
                ? (reapply ? 'Resubmitting…' : 'Submitting…')
                : (reapply ? 'Resubmit for review' : 'Submit application'),
            icon: Icons.send_outlined,
            onPressed: _submitting ? null : _submit,
          ),
          const SizedBox(height: 8),
          Text(
            'Submitting does not activate agent access.',
            style: KsnText.labelMd.variant,
          ),
        ],
      ),
    );
  }
}

class _HowReviewWorksCard extends StatelessWidget {
  const _HowReviewWorksCard();

  @override
  Widget build(BuildContext context) => KsnCard(
    color: KsnColors.surfaceLow,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'HOW REVIEW WORKS',
          style: KsnText.labelSm.variant.weight(FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text('From application to workspace.', style: KsnText.headlineSm),
        const SizedBox(height: 14),
        _step(
          1,
          'Submit your details',
          'Share your experience, service area, and the parcels you work with.',
        ),
        const SizedBox(height: 12),
        _step(
          2,
          'Administrator review',
          'A KSN administrator reviews your application and the details you provided.',
        ),
        const SizedBox(height: 12),
        _step(
          3,
          'Activation or feedback',
          'Approved advisors get workspace access immediately. If changes are needed, you get a note and can reapply.',
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(KsnRadius.md),
            border: Border.all(color: KsnColors.outlineVariant),
          ),
          child: Text(
            'Submitting an application does not activate agent access or publish listings. Workspace tools unlock only after an administrator approves your application.',
            style: KsnText.labelMd.variant,
          ),
        ),
      ],
    ),
  );

  Widget _step(int number, String title, String body) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        width: 24,
        height: 24,
        decoration: const BoxDecoration(
          color: KsnColors.primaryContainer,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: Text(
          '$number',
          style: KsnText.labelSm
              .colored(KsnColors.primary)
              .weight(FontWeight.w700),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: KsnText.labelLg.weight(FontWeight.w700)),
            const SizedBox(height: 2),
            Text(body, style: KsnText.labelMd.variant),
          ],
        ),
      ),
    ],
  );
}
