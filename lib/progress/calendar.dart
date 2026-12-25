/// A calendar day in Europe/Istanbul (spec 7.2: daily resets at Istanbul
/// midnight).
///
/// VARSAYIM: Türkiye has used fixed UTC+3 with no DST since 2016, so the
/// Istanbul date is computed as UTC + 3h without a tz database.
class DayKey implements Comparable<DayKey> {
  const DayKey(this.year, this.month, this.day);

  factory DayKey.istanbul(DateTime instant) {
    final t = instant.toUtc().add(istanbulOffset);
    return DayKey(t.year, t.month, t.day);
  }

  factory DayKey.parse(String s) {
    final p = s.split('-');
    if (p.length != 3) throw FormatException('DayKey: $s');
    return DayKey(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
  }

  static const Duration istanbulOffset = Duration(hours: 3);

  final int year;
  final int month;
  final int day;

  DateTime get _utcNoon => DateTime.utc(year, month, day, 12);

  DayKey addDays(int n) {
    final d = _utcNoon.add(Duration(days: n));
    return DayKey(d.year, d.month, d.day);
  }

  int daysUntil(DayKey other) => other._utcNoon.difference(_utcNoon).inDays;

  /// Monday = 1 ... Sunday = 7.
  int get weekday => _utcNoon.weekday;

  /// Whole weeks since Monday 2024-01-01 (weeks run Monday to Sunday).
  int get weekIndex => const DayKey(2024, 1, 1).daysUntil(this) ~/ 7;

  /// Whole days since 2024-01-01 (for daily rotations).
  int get dayIndex => const DayKey(2024, 1, 1).daysUntil(this);

  String get monthKey => '$year-${month.toString().padLeft(2, '0')}';

  /// Next Istanbul midnight as a UTC instant.
  DateTime get nextMidnightUtc => DateTime.utc(year, month, day).add(const Duration(days: 1)).subtract(istanbulOffset);

  static int daysInMonth(int year, int month) => DateTime.utc(year, month + 1, 0).day;

  @override
  int compareTo(DayKey other) => toString().compareTo(other.toString());

  @override
  bool operator ==(Object other) => other is DayKey && other.year == year && other.month == month && other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => '$year-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
}

/// When the day's single reminder goes off (spec 8), on the player's own
/// clock: 1.1 used Istanbul hours for everyone, so a player in the US got
/// "puzzle ready" around 01:00. The day itself still turns at Istanbul
/// midnight (karar 5).
abstract final class ReminderTimes {
  /// "Streak at risk" for [today]'s puzzle: 20:00 on the device's date as of
  /// [now], but no later than 2 h before the puzzle changes. Turkey keeps
  /// 20:00. West of Turkey, once Istanbul's day has turned while the
  /// device's has not, that evening is over by 20:00, and [today]'s puzzle
  /// runs into the device's next day: 20:00 then, capped the same way (14:00
  /// in New York, 19:00 in London). Null where that would wake the player:
  /// east of Turkey, between midnight and the reset, 2 h before it falls in
  /// the night (04:00 in Tokyo). [utcOffset] stands in for the device's time
  /// zone in tests.
  static DateTime? evening(DateTime now, DayKey today, {Duration? utcOffset}) {
    final local = _wallClock(now, utcOffset);
    var at20 = _instant(local.year, local.month, local.day, 20, utcOffset);
    if (!at20.isAfter(now) && DayKey(local.year, local.month, local.day).compareTo(today) < 0) {
      at20 = _instant(local.year, local.month, local.day + 1, 20, utcOffset);
    }
    final cap = today.nextMidnightUtc.subtract(const Duration(hours: 2));
    if (at20.isBefore(cap)) return at20;
    return _wallClock(cap, utcOffset).hour < 8 ? null : cap;
  }

  /// "New puzzle": the first 09:00 on the device at or after [today]'s
  /// puzzle changes (the next Istanbul midnight).
  static DateTime morning(DayKey today, {Duration? utcOffset}) {
    final reset = today.nextMidnightUtc;
    final local = _wallClock(reset, utcOffset);
    final at9 = _instant(local.year, local.month, local.day, 9, utcOffset);
    return at9.isBefore(reset) ? _instant(local.year, local.month, local.day + 1, 9, utcOffset) : at9;
  }

  /// [t]'s date and time on the device's clock (or at [offset] from UTC).
  static DateTime _wallClock(DateTime t, Duration? offset) => offset == null ? t.toLocal() : t.toUtc().add(offset);

  /// The UTC instant of that wall-clock hour on the device (or at [offset]).
  static DateTime _instant(int y, int m, int d, int h, Duration? offset) =>
      offset == null ? DateTime(y, m, d, h).toUtc() : DateTime.utc(y, m, d, h).subtract(offset);
}
