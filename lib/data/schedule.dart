/// Visit scheduling rules shared with the web client (`src/lib/schedule.ts` and
/// the `available_slots`/`request_viewing` SQL functions).
const List<({String value, String label})> kTimeSlots = [
  (value: '09:00', label: '9:00 AM'),
  (value: '10:30', label: '10:30 AM'),
  (value: '13:30', label: '1:30 PM'),
  (value: '15:00', label: '3:00 PM'),
  (value: '16:30', label: '4:30 PM'),
];

const int kBookingWindowDays = 75;

DateTime startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime addDays(DateTime d, int days) =>
    DateTime(d.year, d.month, d.day + days);

String toDateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime? parseDateKey(String key) {
  final parts = key.split('-');
  if (parts.length != 3) return null;
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return null;
  return DateTime(y, m, d);
}

/// First bookable day: tomorrow (never same-day).
DateTime minBookableDate([DateTime? now]) =>
    addDays(startOfDay(now ?? DateTime.now()), 1);

/// Last bookable day: 75 days from today.
DateTime maxBookableDate([DateTime? now]) =>
    addDays(startOfDay(now ?? DateTime.now()), kBookingWindowDays);

bool isSunday(DateTime d) => d.weekday == DateTime.sunday;

/// Whether `day` falls inside [minBookableDate, maxBookableDate] and the
/// agency is open (Sundays closed).
bool isBookableDay(DateTime day, {DateTime? now}) {
  final d = startOfDay(day);
  final min = minBookableDate(now);
  final max = maxBookableDate(now);
  if (isSunday(d)) return false;
  if (d.isBefore(min) || d.isAfter(max)) return false;
  return true;
}

String formatViewingTime(String value) {
  for (final slot in kTimeSlots) {
    if (slot.value == value) return slot.label;
  }
  final parts = value.split(':');
  final h = int.tryParse(parts.first) ?? 0;
  final m = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
  final hour12 = h == 0 ? 12 : (h > 12 ? h - 12 : h);
  final ap = h >= 12 ? 'PM' : 'AM';
  return '$hour12:${m.toString().padLeft(2, '0')} $ap';
}

const _dowShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _monShort = [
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

String formatViewingDate(String dateKey) {
  final d = parseDateKey(dateKey);
  if (d == null) return dateKey;
  return '${_dowShort[d.weekday - 1]}, ${_monShort[d.month]} ${d.day}, ${d.year}';
}

String formatVisitWhen(String dateKey, String time) {
  final d = parseDateKey(dateKey);
  if (d == null) return '$dateKey · ${formatViewingTime(time)}';
  return '${_dowShort[d.weekday - 1]}, ${_monShort[d.month]} ${d.day} · ${formatViewingTime(time)}';
}

String relativeDayLabel(String dateKey, {DateTime? now}) {
  final d = parseDateKey(dateKey);
  if (d == null) return dateKey;
  final today = startOfDay(now ?? DateTime.now());
  final diff = startOfDay(d).difference(today).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Tomorrow';
  if (diff == -1) return 'Yesterday';
  if (diff > 1) return 'In $diff days';
  return '${diff.abs()} days ago';
}

/// Short date like "Dec 24, 2026" from a date key or ISO timestamp; "—" when
/// missing. Shared by agent billing, boosts, and verification.
String formatShortDate(String? raw) {
  final trimmed = raw?.trim() ?? '';
  if (trimmed.isEmpty) return '—';
  final datePart = trimmed.length >= 10 ? trimmed.substring(0, 10) : trimmed;
  final d = parseDateKey(datePart) ?? DateTime.tryParse(trimmed);
  if (d == null) return trimmed;
  return '${_monShort[d.month]} ${d.day}, ${d.year}';
}

String relativeTimeLabel(String isoStamp, {DateTime? now}) {
  final when = DateTime.tryParse(isoStamp);
  if (when == null) return '';
  final current = now ?? DateTime.now();
  final diff = current.difference(when.toLocal());
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} hr ago';
  if (diff.inDays == 1) return 'Yesterday';
  if (diff.inDays < 7) return '${diff.inDays} days ago';
  return '${_monShort[when.toLocal().month]} ${when.toLocal().day}, ${when.toLocal().year}';
}
