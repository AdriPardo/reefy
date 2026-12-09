/// Which local reminders to leave on the phone when the player stops playing.
///
/// Pure Dart: no plugins, no Flutter. The app calls [planReminders] each time
/// it goes to the background and replaces whatever was scheduled before, so
/// the plan always starts from the moment the player left.
///
/// The rules keep reminders few and gentle:
/// * at most one a day, and only between [ReminderPolicy.earliestHour] and
///   [ReminderPolicy.latestHour] local time;
/// * nothing in the first [ReminderPolicy.minLead] after leaving;
/// * a player who does not come back gets nudged on day 1, 3 and 7, and then
///   the game stops asking.
library;

/// What a reminder is about. The order is the priority when two fall on the
/// same day: the first one wins.
enum ReminderKind {
  /// A daily streak of two or more days is about to break.
  streak,

  /// The weekly league closes soon.
  leagueClosing,

  /// New weekly missions are out.
  weeklyMissions,

  /// "One more round?" the day after the player left.
  comeBack1,

  /// Three days away.
  comeBack3,

  /// A week away. The last one: the game stops chasing after this.
  comeBack7;

  /// Stable notification id on the phone.
  int get id => 100 + index;

  /// Screen a tap opens. Null opens the menu.
  String? get route => switch (this) {
    ReminderKind.leagueClosing => 'rankings',
    ReminderKind.weeklyMissions => 'missions',
    _ => null,
  };
}

/// The player's state when they left, as far as reminders care.
class ReminderInputs {
  const ReminderInputs({
    required this.now,
    this.dailyStreak = 0,
    this.dailyClaimedToday = false,
    this.inLeague = false,
  });

  /// When the player left. Local or UTC; the plan works in local time.
  final DateTime now;

  /// Days in a row the daily reward has been claimed, still alive: claimed
  /// today or yesterday. Zero when the streak is already broken.
  final int dailyStreak;

  /// True when today's daily reward is already claimed.
  final bool dailyClaimedToday;

  /// True when the player has joined the weekly leagues.
  final bool inLeague;
}

class ReminderPolicy {
  const ReminderPolicy({
    this.earliestHour = 10,
    this.latestHour = 21,
    this.eveningHour = 19,
    this.minLead = const Duration(hours: 2),
    this.minStreak = 2,
    this.leagueLead = const Duration(hours: 5),
  });

  /// No reminder before this local hour.
  final int earliestHour;

  /// No reminder at or after this local hour.
  final int latestHour;

  /// When the streak and league reminders like to arrive.
  final int eveningHour;

  /// Quiet time right after the player leaves.
  final Duration minLead;

  /// A streak shorter than this is not worth a reminder.
  final int minStreak;

  /// How long before the league closes (Monday 00:00 UTC) to remind.
  final Duration leagueLead;
}

class PlannedReminder {
  const PlannedReminder({
    required this.kind,
    required this.at,
    this.streak = 0,
  });

  final ReminderKind kind;

  /// Local time to show it.
  final DateTime at;

  /// The streak the player would lose, for the streak reminder text.
  final int streak;

  @override
  String toString() => 'PlannedReminder(${kind.name} at $at)';
}

/// Reminders for a player who leaves at [ReminderInputs.now], soonest first.
List<PlannedReminder> planReminders(
  ReminderInputs inputs, {
  ReminderPolicy policy = const ReminderPolicy(),
}) {
  final DateTime now = inputs.now.toLocal();
  final DateTime earliest = now.add(policy.minLead);
  final List<PlannedReminder> candidates = <PlannedReminder>[];

  void add(ReminderKind kind, DateTime? at, {int streak = 0}) {
    if (at == null || at.isBefore(earliest)) {
      return;
    }
    if (at.hour < policy.earliestHour || at.hour >= policy.latestHour) {
      return;
    }
    candidates.add(PlannedReminder(kind: kind, at: at, streak: streak));
  }

  // Streak: the evening of the first day the player has not claimed yet.
  if (inputs.dailyStreak >= policy.minStreak) {
    final DateTime day = _dayAfter(now, inputs.dailyClaimedToday ? 1 : 0);
    add(
      ReminderKind.streak,
      _at(day, policy.eveningHour),
      streak: inputs.dailyStreak,
    );
  }

  // League: a few hours before the week closes, moved into waking hours.
  if (inputs.inLeague) {
    add(ReminderKind.leagueClosing, _leagueReminder(now, policy));
  }

  // Weekly missions: next Monday morning.
  final DateTime monday = _dayAfter(now, 8 - now.weekday);
  add(ReminderKind.weeklyMissions, _at(monday, policy.earliestHour));

  // Come back: same time of day the player usually plays, clamped.
  final int hour = now.hour.clamp(policy.earliestHour, policy.latestHour - 1);
  add(ReminderKind.comeBack1, _at(_dayAfter(now, 1), hour, now.minute));
  add(ReminderKind.comeBack3, _at(_dayAfter(now, 3), hour, now.minute));
  add(ReminderKind.comeBack7, _at(_dayAfter(now, 7), hour, now.minute));

  // One a day: the highest priority on each date wins.
  candidates.sort((PlannedReminder a, PlannedReminder b) {
    final int byKind = a.kind.index.compareTo(b.kind.index);
    return byKind != 0 ? byKind : a.at.compareTo(b.at);
  });
  final Map<String, PlannedReminder> byDay = <String, PlannedReminder>{};
  for (final PlannedReminder candidate in candidates) {
    byDay.putIfAbsent(_dayKey(candidate.at), () => candidate);
  }
  final List<PlannedReminder> plan = byDay.values.toList()
    ..sort((PlannedReminder a, PlannedReminder b) => a.at.compareTo(b.at));
  return plan;
}

/// Next league close is Monday 00:00 UTC. Remind [ReminderPolicy.leagueLead]
/// before it; if that lands at night, use the evening before instead, and if
/// it lands in the early morning, the previous evening.
DateTime? _leagueReminder(DateTime now, ReminderPolicy policy) {
  final DateTime utc = now.toUtc();
  final DateTime todayUtc = DateTime.utc(utc.year, utc.month, utc.day);
  final DateTime close = todayUtc.add(Duration(days: 8 - utc.weekday));
  DateTime at = close.subtract(policy.leagueLead).toLocal();
  if (at.hour >= policy.latestHour) {
    at = _at(at, policy.eveningHour);
  } else if (at.hour < policy.earliestHour) {
    at = _at(_dayAfter(at, -1), policy.eveningHour);
  }
  return at.isAfter(close.toLocal()) ? null : at;
}

/// Local midnight [days] after [time]'s date. Calendar arithmetic, so a
/// daylight-saving change does not shift the hour.
DateTime _dayAfter(DateTime time, int days) =>
    DateTime(time.year, time.month, time.day + days);

DateTime _at(DateTime day, int hour, [int minute = 0]) =>
    DateTime(day.year, day.month, day.day, hour, minute);

String _dayKey(DateTime time) => '${time.year}-${time.month}-${time.day}';

/// The words of each reminder, in the player's language. The shell's
/// `Strings` implements it.
abstract interface class ReminderCopy {
  /// Android channel name.
  String get notificationChannel;
  String reminderTitle(PlannedReminder reminder);
  String reminderBody(PlannedReminder reminder, {required int bestScore});
}
