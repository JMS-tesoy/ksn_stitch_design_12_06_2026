import '../data/schedule.dart';

const List<String> kWeekdayShortLabels = [
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

const Set<int> kDefaultOpenWeekdays = {2, 3, 4, 5, 6, 7};
const String kMorningWindowLabel = 'Morning · 8–11 AM';
const String kAfternoonWindowLabel = 'Afternoon · 1–5 PM';
const String kLiveVideoNote = 'For OFW & out-of-province buyers';

String weekdayLabel(int weekday) =>
    weekday >= 1 && weekday <= 7 ? kWeekdayShortLabels[weekday - 1] : '';

/// Agent-controlled viewing hours shown on the visit calendar. PHT (UTC+8).
class AgentAvailability {
  const AgentAvailability({
    this.openWeekdays = kDefaultOpenWeekdays,
    this.morning = true,
    this.afternoon = true,
    this.liveVideoWalkthroughs = true,
    this.updatedAt = '',
  });

  final Set<int> openWeekdays;
  final bool morning, afternoon, liveVideoWalkthroughs;
  final String updatedAt;

  bool get hasTimeWindow => morning || afternoon;
  bool get isValid => openWeekdays.isNotEmpty && hasTimeWindow;

  bool isOpenOn(DateTime day) => openWeekdays.contains(day.weekday);

  AgentAvailability toggleWeekday(int weekday) {
    final next = {...openWeekdays};
    if (!next.remove(weekday)) next.add(weekday);
    return copyWith(openWeekdays: next);
  }

  String get openDaysLabel {
    if (openWeekdays.isEmpty) return 'No viewing days selected';
    if (openWeekdays.length == 7) return 'Every day';
    final sorted = openWeekdays.toList()..sort();
    final contiguous =
        sorted.last - sorted.first == sorted.length - 1;
    if (contiguous && sorted.length > 2) {
      return '${weekdayLabel(sorted.first)}–${weekdayLabel(sorted.last)}';
    }
    return sorted.map(weekdayLabel).join(', ');
  }

  String get timeWindowsLabel {
    final parts = <String>[
      if (morning) kMorningWindowLabel,
      if (afternoon) kAfternoonWindowLabel,
    ];
    return parts.isEmpty ? 'No time windows selected' : parts.join(', ');
  }

  static Set<int> _weekdays(dynamic raw) {
    if (raw is! List) return kDefaultOpenWeekdays;
    final parsed = <int>{};
    for (final item in raw) {
      final value = item is num ? item.toInt() : int.tryParse('$item');
      if (value != null && value >= 1 && value <= 7) parsed.add(value);
    }
    return parsed;
  }

  factory AgentAvailability.fromJson(dynamic raw) {
    if (raw is! Map) return const AgentAvailability();
    final map = Map<String, dynamic>.from(raw);
    final days = _weekdays(map['openWeekdays'] ?? map['open_weekdays']);
    return AgentAvailability(
      openWeekdays: days,
      morning: map['morning'] as bool? ?? true,
      afternoon: map['afternoon'] as bool? ?? true,
      liveVideoWalkthroughs:
          map['liveVideoWalkthroughs'] as bool? ??
          map['live_video_walkthroughs'] as bool? ??
          true,
      updatedAt: (map['updatedAt'] ?? map['updated_at']) is String
          ? (map['updatedAt'] ?? map['updated_at']) as String
          : '',
    );
  }

  Map<String, dynamic> toJson() => {
    'openWeekdays': (openWeekdays.toList()..sort()),
    'morning': morning,
    'afternoon': afternoon,
    'liveVideoWalkthroughs': liveVideoWalkthroughs,
  };

  AgentAvailability copyWith({
    Set<int>? openWeekdays,
    bool? morning,
    bool? afternoon,
    bool? liveVideoWalkthroughs,
    String? updatedAt,
  }) => AgentAvailability(
    openWeekdays: openWeekdays ?? this.openWeekdays,
    morning: morning ?? this.morning,
    afternoon: afternoon ?? this.afternoon,
    liveVideoWalkthroughs: liveVideoWalkthroughs ?? this.liveVideoWalkthroughs,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}

/// Monday of the week containing [day].
DateTime startOfWeek(DateTime day) {
  final base = startOfDay(day);
  return addDays(base, -(base.weekday - DateTime.monday));
}

const _weekRangeMonths = [
  '',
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

/// Human week label like "Dec 7 – 13" or "Dec 29 – Jan 4".
String formatWeekRange(DateTime weekStart) {
  final start = startOfDay(weekStart);
  final end = addDays(start, 6);
  final startLabel = '${_weekRangeMonths[start.month]} ${start.day}';
  if (start.month == end.month) return '$startLabel – ${end.day}';
  return '$startLabel – ${_weekRangeMonths[end.month]} ${end.day}';
}
