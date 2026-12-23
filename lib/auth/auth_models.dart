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
  });

  final List<String> propertyTypes;
  final int minBudget;
  final int maxBudget;
  final String contactPreference;
  final bool viewingReminders;
  final bool newListings;
  final bool priceDrops;
  final bool advisorNotes;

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
  final String intent;
  final UserPreferences preferences;
  final bool verified;
  final String memberSince;
  final bool emailConfirmed;
  final bool isAdmin;

  bool get isActiveAgent => role == UserRole.agent && agentStatus == 'active';

  static String _str(dynamic value) =>
      value is String ? value : (value == null ? '' : value.toString());

  factory KsnProfile.fromRow(
    Map<String, dynamic> row, {
    required String email,
    bool emailConfirmed = false,
    bool isAdmin = false,
  }) {
    final roleRaw = _str(row['role']);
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
      role: roleRaw == 'agent' ? UserRole.agent : UserRole.buyer,
      agentStatus: _str(row['agent_status']).isEmpty
          ? 'none'
          : _str(row['agent_status']),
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
