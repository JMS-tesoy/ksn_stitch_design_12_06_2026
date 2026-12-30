import '../models/models.dart';

class AccountIntentOption {
  const AccountIntentOption(this.value, this.label, this.description);

  final String value;
  final String label;
  final String description;
}

const List<AccountIntentOption> kIntentOptions = [
  AccountIntentOption('home', 'Build a home', 'A quiet parcel to settle on.'),
  AccountIntentOption('investment', 'Invest', 'Land with long-term value.'),
  AccountIntentOption(
    'farm',
    'Farm or retreat',
    'Space, soil, and slower days.',
  ),
  AccountIntentOption(
    'browsing',
    'Browse first',
    'See what the island offers.',
  ),
];

class AccountTypeOption {
  const AccountTypeOption(
    this.value,
    this.label,
    this.description,
    this.signupTitle,
  );

  final String value;
  final String label;
  final String description;
  final String signupTitle;
}

const String kAccountTypeBuyer = 'buyer';
const String kAccountTypeAgent = 'agent';

const List<AccountTypeOption> kAccountTypeOptions = [
  AccountTypeOption(
    kAccountTypeBuyer,
    'Buyer',
    'Looking for land',
    "I'm looking for land / property",
  ),
  AccountTypeOption(
    kAccountTypeAgent,
    'Agent',
    'Listing land',
    "I'm an agent / owner",
  ),
];

const List<String> kAccountTypeValues = [kAccountTypeBuyer, kAccountTypeAgent];

const String kSellerTypeBroker = 'broker';
const String kSellerTypeSalesperson = 'salesperson';
const String kSellerTypeOwner = 'owner';

class SellerTypeOption {
  const SellerTypeOption(this.value, this.label);

  final String value;
  final String label;
}

const List<SellerTypeOption> kSellerTypeOptions = [
  SellerTypeOption(kSellerTypeBroker, 'Broker'),
  SellerTypeOption(kSellerTypeSalesperson, 'Salesperson'),
  SellerTypeOption(kSellerTypeOwner, 'Direct Owner'),
];

const List<String> kSellerTypeValues = [
  kSellerTypeBroker,
  kSellerTypeSalesperson,
  kSellerTypeOwner,
];

String accountTypeLabel(String value) {
  for (final option in kAccountTypeOptions) {
    if (option.value == value) return option.label;
  }
  return kAccountTypeOptions.first.label;
}

String accountTypeSignupTitle(String value) {
  for (final option in kAccountTypeOptions) {
    if (option.value == value) return option.signupTitle;
  }
  return kAccountTypeOptions.first.signupTitle;
}

String sellerTypeLabel(String value) {
  for (final option in kSellerTypeOptions) {
    if (option.value == value) return option.label;
  }
  return '';
}

const List<String> kPropertyTypeOptions = [
  'Residential Lot',
  'Agricultural Land',
  'Vacant Land',
  'Coastal Land',
  'Commercial Lot',
];

const List<String> kAvatarTones = ['forest', 'clay', 'sun', 'moss', 'sage'];

const List<String> kContactPreferences = ['email', 'phone', 'either'];

class UserPreferences {
  const UserPreferences({
    this.propertyTypes = const ['Residential Lot', 'Coastal Land'],
    this.minBudget = 2000000,
    this.maxBudget = 8000000,
    this.contactPreference = 'email',
    this.viewingReminders = true,
    this.newListings = true,
    this.priceDrops = false,
    this.advisorNotes = true,
    this.preferredProvince = '',
    this.targetCities = const [],
  });

  final List<String> propertyTypes;
  final int minBudget;
  final int maxBudget;
  final String contactPreference;
  final bool viewingReminders;
  final bool newListings;
  final bool priceDrops;
  final bool advisorNotes;
  final String preferredProvince;
  final List<String> targetCities;

  factory UserPreferences.fromJson(dynamic raw) {
    if (raw is! Map) return const UserPreferences();
    final map = Map<String, dynamic>.from(raw);
    final types = map['propertyTypes'];
    final minBudget = (map['minBudget'] as num?)?.toInt();
    final maxBudget = (map['maxBudget'] as num?)?.toInt();
    final contact = map['contactPreference'] as String?;
    return UserPreferences(
      propertyTypes: types is List
          ? types.map((e) => e.toString()).toList()
          : const ['Residential Lot', 'Coastal Land'],
      minBudget: minBudget ?? 2000000,
      maxBudget: maxBudget ?? 8000000,
      contactPreference: kContactPreferences.contains(contact)
          ? contact!
          : 'email',
      viewingReminders: map['viewingReminders'] as bool? ?? true,
      newListings: map['newListings'] as bool? ?? true,
      priceDrops: map['priceDrops'] as bool? ?? false,
      advisorNotes: map['advisorNotes'] as bool? ?? true,
      preferredProvince: map['preferredProvince'] is String
          ? map['preferredProvince'] as String
          : '',
      targetCities: map['targetCities'] is List
          ? (map['targetCities'] as List).map((e) => e.toString()).toList()
          : const [],
    );
  }

  Map<String, dynamic> toJson() => {
    'propertyTypes': propertyTypes,
    'minBudget': minBudget,
    'maxBudget': maxBudget,
    'contactPreference': contactPreference,
    'viewingReminders': viewingReminders,
    'newListings': newListings,
    'priceDrops': priceDrops,
    'advisorNotes': advisorNotes,
    'preferredProvince': preferredProvince,
    'targetCities': targetCities,
  };

  UserPreferences copyWith({
    List<String>? propertyTypes,
    int? minBudget,
    int? maxBudget,
    String? contactPreference,
    bool? viewingReminders,
    bool? newListings,
    bool? priceDrops,
    bool? advisorNotes,
    String? preferredProvince,
    List<String>? targetCities,
  }) {
    return UserPreferences(
      propertyTypes: propertyTypes ?? this.propertyTypes,
      minBudget: minBudget ?? this.minBudget,
      maxBudget: maxBudget ?? this.maxBudget,
      contactPreference: contactPreference ?? this.contactPreference,
      viewingReminders: viewingReminders ?? this.viewingReminders,
      newListings: newListings ?? this.newListings,
      priceDrops: priceDrops ?? this.priceDrops,
      advisorNotes: advisorNotes ?? this.advisorNotes,
      preferredProvince: preferredProvince ?? this.preferredProvince,
      targetCities: targetCities ?? this.targetCities,
    );
  }
}

class KsnProfile {
  const KsnProfile({
    required this.id,
    required this.name,
    required this.email,
    this.phone = '',
    this.location = '',
    this.bio = '',
    this.avatarTone = 'forest',
    this.avatarPath,
    this.role = UserRole.buyer,
    this.agentStatus = 'none',
    this.accountType = kAccountTypeBuyer,
    this.sellerType = '',
    this.agencyName = '',
    this.prcLicenseNo = '',
    this.dhsudRegNo = '',
    this.supervisingBrokerPrc = '',
    this.licenseValidUntil = '',
    this.leadSmsAlerts = true,
    this.intent = 'browsing',
    this.preferences = const UserPreferences(),
    this.verified = false,
    this.memberSince = '',
    this.emailConfirmed = false,
    this.isAdmin = false,
  });

  final String id;
  final String name;
  final String email;
  final String phone;
  final String location;
  final String bio;
  final String avatarTone;
  final String? avatarPath;
  final UserRole role;
  final String agentStatus;
  final String accountType;
  final String sellerType;
  final String agencyName;
  final String prcLicenseNo;
  final String dhsudRegNo;
  final String supervisingBrokerPrc;
  final String licenseValidUntil;
  final bool leadSmsAlerts;
  final String intent;
  final UserPreferences preferences;
  final bool verified;
  final String memberSince;
  final bool emailConfirmed;
  final bool isAdmin;

  bool get isActiveAgent => role == UserRole.agent && agentStatus == 'active';
  bool get isAgentAccount => accountType == kAccountTypeAgent;

  static String _str(dynamic value) =>
      value is String ? value : (value == null ? '' : value.toString());

  static String _dateString(dynamic value) {
    final raw = _str(value).trim();
    return raw.length >= 10 ? raw.substring(0, 10) : raw;
  }

  factory KsnProfile.fromRow(
    Map<String, dynamic> row, {
    required String email,
    bool emailConfirmed = false,
    bool isAdmin = false,
  }) {
    final roleRaw = _str(row['role']);
    final role = roleRaw == 'agent' ? UserRole.agent : UserRole.buyer;
    final accountRaw = _str(row['account_type']).trim().toLowerCase();
    final accountType = kAccountTypeValues.contains(accountRaw)
        ? accountRaw
        : (role == UserRole.agent ? kAccountTypeAgent : kAccountTypeBuyer);
    final sellerRaw = _str(row['seller_type']).trim().toLowerCase();
    final sellerType =
        accountType == kAccountTypeAgent &&
            kSellerTypeValues.contains(sellerRaw)
        ? sellerRaw
        : '';
    final tone = _str(row['avatar_tone']);
    final avatar = row['avatar_path'];
    return KsnProfile(
      id: _str(row['id']),
      name: _str(row['name']),
      email: email,
      phone: _str(row['phone']),
      location: _str(row['location']),
      bio: _str(row['bio']),
      avatarTone: kAvatarTones.contains(tone) ? tone : 'forest',
      avatarPath: avatar is String && avatar.isNotEmpty ? avatar : null,
      role: role,
      agentStatus: _str(row['agent_status']).isEmpty
          ? 'none'
          : _str(row['agent_status']),
      accountType: accountType,
      sellerType: sellerType,
      agencyName: _str(row['agency_name']).trim(),
      prcLicenseNo: _str(row['prc_license_no']).trim(),
      dhsudRegNo: _str(row['dhsud_reg_no']).trim(),
      supervisingBrokerPrc: _str(row['supervising_broker_prc']).trim(),
      licenseValidUntil: _dateString(row['license_valid_until']),
      leadSmsAlerts: row['lead_sms_alerts'] as bool? ?? true,
      intent: _str(row['intent']).isEmpty ? 'browsing' : _str(row['intent']),
      preferences: UserPreferences.fromJson(row['preferences']),
      verified: row['verified'] as bool? ?? false,
      memberSince: _str(row['member_since']),
      emailConfirmed: emailConfirmed,
      isAdmin: isAdmin,
    );
  }

  KsnProfile copyWith({
    String? name,
    String? email,
    String? phone,
    String? location,
    String? bio,
    String? avatarTone,
    String? avatarPath,
    bool clearAvatarPath = false,
    UserRole? role,
    String? agentStatus,
    String? accountType,
    String? sellerType,
    String? agencyName,
    String? prcLicenseNo,
    String? dhsudRegNo,
    String? supervisingBrokerPrc,
    String? licenseValidUntil,
    bool? leadSmsAlerts,
    String? intent,
    UserPreferences? preferences,
    bool? verified,
    String? memberSince,
    bool? emailConfirmed,
    bool? isAdmin,
  }) {
    return KsnProfile(
      id: id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      location: location ?? this.location,
      bio: bio ?? this.bio,
      avatarTone: avatarTone ?? this.avatarTone,
      avatarPath: clearAvatarPath ? null : (avatarPath ?? this.avatarPath),
      role: role ?? this.role,
      agentStatus: agentStatus ?? this.agentStatus,
      accountType: accountType ?? this.accountType,
      sellerType: sellerType ?? this.sellerType,
      agencyName: agencyName ?? this.agencyName,
      prcLicenseNo: prcLicenseNo ?? this.prcLicenseNo,
      dhsudRegNo: dhsudRegNo ?? this.dhsudRegNo,
      supervisingBrokerPrc:
          supervisingBrokerPrc ?? this.supervisingBrokerPrc,
      licenseValidUntil: licenseValidUntil ?? this.licenseValidUntil,
      leadSmsAlerts: leadSmsAlerts ?? this.leadSmsAlerts,
      intent: intent ?? this.intent,
      preferences: preferences ?? this.preferences,
      verified: verified ?? this.verified,
      memberSince: memberSince ?? this.memberSince,
      emailConfirmed: emailConfirmed ?? this.emailConfirmed,
      isAdmin: isAdmin ?? this.isAdmin,
    );
  }
}

String getInitials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) return 'K';
  final first = parts.first[0];
  final last = parts.length > 1 ? parts.last[0] : '';
  return (first + last).toUpperCase();
}

const List<String> _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String sellerTypeOrDefault(String value) =>
    kSellerTypeValues.contains(value) ? value : kSellerTypeBroker;

String formatLicenseValidUntil(String raw) {
  final parsed = DateTime.tryParse(raw.trim());
  if (parsed == null) return raw.trim();
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return '${months[parsed.month - 1]} ${parsed.year}';
}

String formatMemberSince(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return 'This session';
  final parsed = DateTime.tryParse(trimmed);
  if (parsed == null) return trimmed;
  return '${_months[parsed.month - 1]} ${parsed.year}';
}

String intentLabel(String value) {
  for (final option in kIntentOptions) {
    if (option.value == value) return option.label;
  }
  return kIntentOptions.last.label;
}

String contactPreferenceLabel(String value) {
  switch (value) {
    case 'phone':
      return 'Phone call';
    case 'either':
      return 'Email or phone';
    default:
      return 'Email';
  }
}
