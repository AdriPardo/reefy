/// Week keys for leagues and the weekly board.
///
/// Weeks run from Monday 00:00 UTC. The server computes the same keys in
/// backend/functions/src/rules/calendar.ts, so change both together.
abstract final class OnlineCalendar {
  /// ISO 8601 week of [moment] in UTC, as `2026-W49`.
  static String weekKey(DateTime moment) {
    final DateTime utc = moment.toUtc();
    final DateTime day = DateTime.utc(utc.year, utc.month, utc.day);
    // The Thursday of this week decides the ISO year.
    final DateTime thursday = day.add(Duration(days: 4 - day.weekday));
    final int year = thursday.year;
    final int ordinal = thursday.difference(DateTime.utc(year)).inDays + 1;
    final int week = ((ordinal - 1) ~/ 7) + 1;
    return '$year-W${week.toString().padLeft(2, '0')}';
  }

  /// The next Monday 00:00 UTC after [moment].
  static DateTime weekEnd(DateTime moment) {
    final DateTime utc = moment.toUtc();
    final DateTime day = DateTime.utc(utc.year, utc.month, utc.day);
    return day.add(Duration(days: 8 - day.weekday));
  }

  /// Board id the server writes for [kind]. [localDay] is the player's local
  /// date (`2026-12-03`), used by the daily run board.
  static String boardId(BoardKind kind, DateTime now, String localDay) {
    return switch (kind) {
      BoardKind.allTime => 'alltime',
      BoardKind.week => 'week-${weekKey(now)}',
      BoardKind.daily => 'daily-$localDay',
    };
  }
}

/// The three global boards.
enum BoardKind { week, allTime, daily }
