import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../auth/auth_controller.dart';
import '../../auth/auth_models.dart';
import '../../auth/auth_policy.dart';
import '../../auth/auth_service.dart';
import '../../auth/avatar_prep.dart';
import '../../config/supabase_config.dart';
import '../../models/agent_services.dart';
import '../../router/navigation.dart';
import '../../state/agent_services_providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ksn_widgets.dart';

class AgentProfileScreen extends ConsumerStatefulWidget {
  const AgentProfileScreen({super.key});

  @override
  ConsumerState<AgentProfileScreen> createState() => _AgentProfileScreenState();
}

class _AgentProfileScreenState extends ConsumerState<AgentProfileScreen> {
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _location;
  late final TextEditingController _bio;
  late final TextEditingController _agency;
  late final TextEditingController _prc;
  late final TextEditingController _dhsud;
  late final TextEditingController _supervising;
  late final TextEditingController _licenseDate;

  late String _sellerType;
  late bool _leadSmsAlerts;

  bool _saving = false;
  bool _switching = false;
  bool _avatarBusy = false;
  bool _signingOut = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final profile = ref.read(authProvider).profile;
    _name = TextEditingController(text: profile?.name ?? '');
    _phone = TextEditingController(text: profile?.phone ?? '');
    _location = TextEditingController(text: profile?.location ?? '');
    _bio = TextEditingController(text: profile?.bio ?? '');
    _agency = TextEditingController(text: profile?.agencyName ?? '');
    _prc = TextEditingController(text: profile?.prcLicenseNo ?? '');
    _dhsud = TextEditingController(text: profile?.dhsudRegNo ?? '');
    _supervising = TextEditingController(
      text: profile?.supervisingBrokerPrc ?? '',
    );
    _licenseDate = TextEditingController(text: profile?.licenseValidUntil ?? '');
    _sellerType = sellerTypeOrDefault(profile?.sellerType ?? '');
    _leadSmsAlerts = profile?.leadSmsAlerts ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _location.dispose();
    _bio.dispose();
    _agency.dispose();
    _prc.dispose();
    _dhsud.dispose();
    _supervising.dispose();
    _licenseDate.dispose();
    super.dispose();
  }

  bool get _busy => _saving || _switching || _avatarBusy || _signingOut;

  Future<void> _pickPhoto() async {
    if (_avatarBusy) return;
    XFile? picked;
    try {
      picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    } on MissingPluginException {
      if (mounted) {
        setState(() => _error = 'Photo picker is not available on this device.');
      }
      return;
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'We could not open your photo library.');
      }
      return;
    }
    if (picked == null || !mounted) return;
    setState(() {
      _avatarBusy = true;
      _error = null;
    });
    try {
      final bytes = await picked.readAsBytes();
      final prepared = prepareAvatar(bytes);
      await ref.read(authProvider.notifier).changeAvatar(prepared);
      if (mounted) showKsnToast(context, 'Profile photo updated.');
    } catch (error) {
      if (mounted) setState(() => _error = authFailureMessage(error));
    } finally {
      if (mounted) setState(() => _avatarBusy = false);
    }
  }

  Future<void> _save() async {
    if (_busy) return;
    final name = _name.text.trim();
    if (name.length < 2 || name.length > 120) {
      setState(() => _error = 'Enter your full legal name (2–120 characters).');
      return;
    }
    final rawPhone = _phone.text.trim();
    if (rawPhone.isNotEmpty) {
      final problem = phoneError(rawPhone);
      if (problem != null) {
        setState(() => _error = problem);
        return;
      }
    }
    final phone = rawPhone.isEmpty ? '' : (normalizePhone(rawPhone) ?? '');
    final location = _location.text.trim();
    if (location.length > 120) {
      setState(() => _error = 'Keep your coverage area under 120 characters.');
      return;
    }
    final bio = _bio.text.trim();
    if (bio.length > 500) {
      setState(() => _error = 'Keep your bio under 500 characters.');
      return;
    }
    final agency = _agency.text.trim();
    if (agency.length > 160) {
      setState(
        () => _error = 'Keep the agency or brokerage name under 160 characters.',
      );
      return;
    }
    final isOwner = _sellerType == kSellerTypeOwner;
    final prc = isOwner ? '' : _prc.text.trim();
    final dhsud = isOwner ? '' : _dhsud.text.trim();
    final supervising = isOwner ? '' : _supervising.text.trim();
    final licenseDate = isOwner ? '' : _licenseDate.text.trim();
    if (prc.length > 40 ||
        dhsud.length > 40 ||
        supervising.length > 40) {
      setState(() => _error = 'Keep licence and registration numbers under 40 characters.');
      return;
    }
    if (_sellerType == kSellerTypeSalesperson && supervising.isEmpty) {
      setState(
        () => _error = 'Add your supervising broker’s PRC number.',
      );
      return;
    }
    if (licenseDate.isNotEmpty) {
      final validShape = RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(licenseDate);
      if (!validShape || DateTime.tryParse(licenseDate) == null) {
        setState(
          () => _error = 'Enter the licence expiry date as YYYY-MM-DD.',
        );
        return;
      }
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(authProvider.notifier).updateAgentProfile(
        name: name,
        phone: phone,
        location: location,
        bio: bio,
        agencyName: isOwner ? '' : agency,
        sellerType: _sellerType,
        prcLicenseNo: prc,
        dhsudRegNo: dhsud,
        supervisingBrokerPrc: supervising,
        licenseValidUntil: licenseDate,
        leadSmsAlerts: _leadSmsAlerts,
      );
      if (!mounted) return;
      showKsnToast(
        context,
        isOwner ? 'Owner profile saved.' : 'Agent profile saved.',
      );
    } catch (error) {
      if (mounted) setState(() => _error = authFailureMessage(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _switchToBuyer() async {
    if (_busy) return;
    setState(() {
      _switching = true;
      _error = null;
    });
    try {
      await ref
          .read(authProvider.notifier)
          .switchPersona(kAccountTypeBuyer);
      if (!mounted) return;
      showKsnToast(context, 'Switched to buyer mode.');
      context.go(kBuyerHome);
    } catch (error) {
      if (mounted) setState(() => _error = authFailureMessage(error));
    } finally {
      if (mounted) setState(() => _switching = false);
    }
  }

  Future<void> _signOut() async {
    if (_signingOut) return;
    final router = GoRouter.of(context);
    setState(() => _signingOut = true);
    try {
      await ref.read(authProvider.notifier).signOut();
    } catch (error) {
      if (mounted) {
        setState(() => _signingOut = false);
        showKsnToast(context, authFailureMessage(error));
      }
      return;
    }
    if (mounted) showKsnToast(context, 'Signed out.');
    router.go('/buyer/home');
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(authProvider).profile;
    final services = ref.watch(agentServicesProvider).valueOrNull;
    final verification =
        services?.verification ?? AgentVerification.initial();
    final isOwner = _sellerType == kSellerTypeOwner;
    final verified = verification.status == 'verified';
    final title = isOwner
        ? 'Owner profile'
        : verified
        ? 'Agent profile'
        : 'Seller verification';

    return KsnPage(
      title: title,
      subtitle: 'Agent workspace',
      onBack: () => ksnPop(context, fallback: '/agent/dashboard'),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          KsnButton(
            key: const Key('agent-profile-save'),
            label: _saving
                ? 'Saving…'
                : isOwner
                ? 'Save owner profile'
                : 'Save agent profile',
            icon: Icons.save_outlined,
            height: 48,
            onPressed: _busy ? null : _save,
          ),
          const SizedBox(height: 8),
          KsnButton(
            key: const Key('agent-profile-switch-buyer'),
            label: _switching
                ? 'Switching…'
                : isOwner
                ? 'Switch to buyer account'
                : 'Switch to Buyer Mode',
            style: KsnButtonStyle.outlined,
            icon: Icons.swap_horiz,
            height: 44,
            onPressed: _busy ? null : _switchToBuyer,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: KsnButton(
                  label: 'Account security',
                  style: KsnButtonStyle.outlined,
                  icon: Icons.shield_outlined,
                  height: 42,
                  onPressed: () => context.push('/profile/security'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: KsnButton(
                  label: _signingOut ? 'Signing out...' : 'Sign out',
                  style: KsnButtonStyle.outlined,
                  icon: Icons.logout,
                  height: 42,
                  onPressed: _signingOut ? null : _signOut,
                ),
              ),
            ],
          ),
        ],
      ),
      child: profile == null
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: KsnLoading(label: 'Loading profile…'),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _profileHeader(profile, verified),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  KsnNotice(
                    message: _error!,
                    tone: KsnNoticeTone.error,
                    icon: Icons.error_outline,
                  ),
                ],
                const SizedBox(height: 12),
                _trustCard(profile, verification),
                const SizedBox(height: 16),
                _credentialsSection(profile, verification),
                const SizedBox(height: 16),
                _detailsSection(profile, isOwner),
                const SizedBox(height: 4),
                _accountDetailsCard(profile),
              ],
            ),
    );
  }

  Widget _profileHeader(KsnProfile profile, bool verified) {
    final tone = ksnAvatarToneColors(profile.avatarTone);
    final location = profile.location.trim();
    final roleLabel = switch (_sellerType) {
      kSellerTypeOwner => 'Direct Landowner',
      kSellerTypeSalesperson => 'Salesperson',
      _ => 'Real Estate Broker',
    };
    return KsnCard(
      color: KsnColors.surfaceLow,
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          GestureDetector(
            key: const Key('agent-profile-avatar'),
            onTap: _avatarBusy ? null : _pickPhoto,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                KsnAvatar(
                  initials: getInitials(profile.name),
                  url: SupabaseConfig.avatarPublicUrl(profile.avatarPath),
                  size: 72,
                  bg: tone.bg,
                  fg: tone.fg,
                ),
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: KsnColors.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: KsnColors.surfaceLow, width: 2),
                    ),
                    child: _avatarBusy
                        ? const Padding(
                            padding: EdgeInsets.all(6),
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: KsnColors.onPrimary,
                            ),
                          )
                        : const Icon(
                            Icons.photo_camera_outlined,
                            size: 13,
                            color: KsnColors.onPrimary,
                          ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        profile.name,
                        style: KsnText.headlineSm,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (verified) ...[
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.verified,
                        size: 18,
                        color: KsnColors.primary,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  location.isEmpty
                      ? roleLabel
                      : '$roleLabel · $location',
                  style: KsnText.labelMd.variant,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(profile.email, style: KsnText.labelMd.variant),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _trustCard(KsnProfile profile, AgentVerification verification) {
    final isOwner = _sellerType == kSellerTypeOwner;
    final status = verification.status;
    final verified = status == 'verified';
    final inReview = status == 'in_review';
    final statusLabel = verified
        ? (isOwner ? 'Direct Owner' : 'PRC Verified')
        : inReview
        ? 'In review'
        : 'Unverified';
    final statusIcon = verified
        ? Icons.verified
        : inReview
        ? Icons.schedule_outlined
        : Icons.gpp_maybe_outlined;

    Widget trustRow(String label, String value) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: KsnText.labelMd.variant)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: KsnText.labelMd.weight(FontWeight.w600),
            ),
          ),
        ],
      ),
    );

    final rows = <(String, String)>[];
    if (isOwner) {
      final hasId = verification.hasFile('identity');
      final hasTitle = verification.hasFile('authority');
      rows.add((
        'Gov’t ID',
        !hasId
            ? 'Required'
            : verified
            ? 'Verified'
            : 'Uploaded',
      ));
      rows.add((
        'Title Ownership',
        !hasTitle
            ? 'TCT needed'
            : verified
            ? 'Matches TCT'
            : 'TCT uploaded',
      ));
      rows.add(('Required', 'Gov’t ID + TCT'));
    } else {
      final prc = profile.prcLicenseNo.trim();
      final dhsud = profile.dhsudRegNo.trim();
      final supervising = profile.supervisingBrokerPrc.trim();
      final validUntil = formatLicenseValidUntil(profile.licenseValidUntil);
      rows.add(('PRC License No.', prc.isEmpty ? 'Not provided' : prc));
      rows.add(('DHSUD Reg. No.', dhsud.isEmpty ? 'Not provided' : dhsud));
      if (_sellerType == kSellerTypeSalesperson) {
        rows.add((
          'Supervising Broker PRC No.',
          supervising.isEmpty ? 'Not provided' : supervising,
        ));
      }
      rows.add(('Valid until', validUntil.isEmpty ? 'Not set' : validUntil));
    }

    final reviewNote = verification.reviewNote?.trim() ?? '';
    final String callout;
    if (verified) {
      callout = isOwner
          ? 'Owner verification approved. Your government ID and title are on record with KSN.'
          : 'PRC licence and seller authority are on record with KSN.';
    } else if (inReview) {
      callout =
          'KSN is reviewing your documents. You can keep editing your profile while review is in progress.';
    } else if (reviewNote.isNotEmpty) {
      callout = 'KSN asked for changes: $reviewNote';
    } else {
      callout = isOwner
          ? 'Upload your government ID and the TCT for your lot to earn the Verified badge.'
          : 'Upload your government ID, PRC licence, and seller authority to earn the Verified badge.';
    }

    return KsnCard(
      color: KsnColors.surfaceLow,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'ACCREDITATION & TRUST',
                  style: KsnText.labelSm.variant.weight(FontWeight.w700),
                ),
              ),
              const SizedBox(width: 8),
              KsnPill(
                statusLabel,
                icon: statusIcon,
                bg: verified
                    ? KsnColors.primaryContainer
                    : inReview
                    ? KsnColors.primaryContainer
                    : KsnColors.secondaryContainer,
                fg: verified || inReview
                    ? KsnColors.onPrimaryContainer
                    : KsnColors.onSecondaryContainer,
              ),
            ],
          ),
          const SizedBox(height: 4),
          for (final row in rows) trustRow(row.$1, row.$2),
          const SizedBox(height: 12),
          KsnNotice(
            message: callout,
            icon: statusIcon,
          ),
          const SizedBox(height: 12),
          KsnButton(
            label: status == 'action_required'
                ? 'Upload verification documents'
                : 'View verification documents',
            style: KsnButtonStyle.outlined,
            trailingIcon: Icons.arrow_forward,
            height: 40,
            onPressed: () => context.push('/agent/verification'),
          ),
        ],
      ),
    );
  }

  Widget _credentialsSection(
    KsnProfile profile,
    AgentVerification verification,
  ) {
    final isOwner = _sellerType == kSellerTypeOwner;
    return KsnCard(
      color: KsnColors.surfaceLow,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'CREDENTIALS & DOCUMENTS',
            style: KsnText.labelSm.variant.weight(FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text('Account type', style: KsnText.labelMd.variant),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final option in kSellerTypeOptions)
                KsnChip(
                  option.label,
                  key: Key('seller-type-${option.value}'),
                  selected: _sellerType == option.value,
                  onTap: _busy
                      ? null
                      : () {
                          setState(() {
                            _sellerType = option.value;
                            _error = null;
                          });
                        },
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (isOwner)
            Text(
              'Direct owners verify with a government ID and the Transfer Certificate of Title (TCT) for each lot. The latest Tax Declaration / RPT is optional.',
              style: KsnText.labelMd.variant,
            )
          else ...[
            Text(
              _sellerType == kSellerTypeSalesperson
                  ? 'Salespersons verify with a PRC licence, seller authority, and the supervising broker’s PRC number.'
                  : 'Brokers verify with a PRC licence and seller authority.',
              style: KsnText.labelMd.variant,
            ),
            const SizedBox(height: 12),
            KsnTextField(
              key: const Key('agent-profile-prc'),
              label: 'PRC License No.',
              hint: 'e.g. 0012345',
              controller: _prc,
            ),
            const SizedBox(height: 12),
            KsnTextField(
              key: const Key('agent-profile-dhsud'),
              label: 'DHSUD Reg. No.',
              hint: 'Registration number',
              controller: _dhsud,
            ),
            if (_sellerType == kSellerTypeSalesperson) ...[
              const SizedBox(height: 12),
              KsnTextField(
                key: const Key('agent-profile-supervisor'),
                label: 'Supervising Broker PRC No.',
                hint: 'Required for salespersons',
                controller: _supervising,
              ),
            ],
            const SizedBox(height: 12),
            KsnTextField(
              key: const Key('agent-profile-license-date'),
              label: 'License valid until',
              hint: 'YYYY-MM-DD',
              controller: _licenseDate,
              keyboardType: TextInputType.datetime,
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final doc
                  in verificationDocsForSellerType(_sellerType))
                KsnPill(
                  '${doc.label}: ${verification.hasFile(doc.id) ? 'On file' : 'Needed'}',
                  bg: verification.hasFile(doc.id)
                      ? KsnColors.primaryContainer
                      : KsnColors.secondaryContainer,
                  fg: verification.hasFile(doc.id)
                      ? KsnColors.onPrimaryContainer
                      : KsnColors.onSecondaryContainer,
                  icon: verification.hasFile(doc.id)
                      ? Icons.check_circle_outline
                      : Icons.upload_file_outlined,
                  wrapLabel: true,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _detailsSection(KsnProfile profile, bool isOwner) {
    return KsnCard(
      color: KsnColors.surfaceLow,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isOwner ? 'SELLER & CONTACT DETAILS' : 'BROKERAGE DETAILS',
            style: KsnText.labelSm.variant.weight(FontWeight.w700),
          ),
          const SizedBox(height: 12),
          KsnTextField(
            key: const Key('agent-profile-name'),
            label: 'Full name (as shown on ID)',
            hint: 'Full legal name',
            controller: _name,
          ),
          if (!isOwner) ...[
            const SizedBox(height: 12),
            KsnTextField(
              key: const Key('agent-profile-agency'),
              label: 'Agency / Brokerage name',
              hint: 'e.g. Negros Land Realty',
              controller: _agency,
            ),
          ],
          const SizedBox(height: 12),
          KsnTextField(
            key: const Key('agent-profile-location'),
            label: isOwner ? 'Property location(s)' : 'Coverage areas',
            hint: isOwner
                ? 'e.g. Dauin, Negros Oriental'
                : 'e.g. Bacolod City, Talisay City',
            controller: _location,
          ),
          const SizedBox(height: 12),
          KsnTextField(
            key: const Key('agent-profile-phone'),
            label: isOwner ? 'Phone / Viber' : 'Office phone / Viber',
            hint: phoneHint,
            controller: _phone,
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 12),
          KsnTextField(
            key: const Key('agent-profile-bio'),
            label: 'Short bio',
            hint: isOwner
                ? 'Tell buyers about your lot and what makes it worth a visit.'
                : 'Tell buyers how you help them find the right lot.',
            controller: _bio,
            maxLines: 3,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Instant lead SMS alerts',
                      style: KsnText.labelLg.weight(FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Notify on new buyer inquiries & bookings',
                      style: KsnText.labelMd.variant,
                    ),
                  ],
                ),
              ),
              Switch(
                key: const Key('agent-profile-sms'),
                value: _leadSmsAlerts,
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _leadSmsAlerts = value),
                activeThumbColor: KsnColors.onPrimary,
                activeTrackColor: KsnColors.primary,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _accountDetailsCard(KsnProfile profile) {
    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: KsnText.labelSm.variant.weight(FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(value, style: KsnText.labelMd),
        ],
      ),
    );
    return KsnCard(
      color: KsnColors.surfaceLow,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'ACCOUNT DETAILS',
            style: KsnText.labelMd.variant.weight(FontWeight.w700),
          ),
          row('Email', profile.email),
          row(
            'Mobile',
            profile.phone.trim().isEmpty ? 'Not provided' : profile.phone,
          ),
          row(
            'Member since',
            formatMemberSince(profile.memberSince).trim().isEmpty
                ? '—'
                : formatMemberSince(profile.memberSince),
          ),
        ],
      ),
    );
  }
}
