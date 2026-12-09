/**
 * Week and day keys. Leagues and the weekly board run from Monday 00:00 UTC to
 * the next Monday. The Dart client computes the same keys in
 * lib/online/calendar.dart, so change both together.
 */

const DAY_MS = 24 * 60 * 60 * 1000;

/** ISO 8601 week of [date] in UTC, as `2026-W49`. */
export function weekKey(date: Date): string {
  const day = new Date(
    Date.UTC(date.getUTCFullYear(), date.getUTCMonth(), date.getUTCDate()),
  );
  const weekday = day.getUTCDay() === 0 ? 7 : day.getUTCDay();
  // Thursday of this week decides the ISO year.
  day.setUTCDate(day.getUTCDate() + 4 - weekday);
  const year = day.getUTCFullYear();
  const firstDay = Date.UTC(year, 0, 1);
  const week = Math.ceil(((day.getTime() - firstDay) / DAY_MS + 1) / 7);
  return `${year}-W${String(week).padStart(2, '0')}`;
}

/** Monday 00:00 UTC of the week that holds [date]. */
export function weekStart(date: Date): Date {
  const weekday = date.getUTCDay() === 0 ? 7 : date.getUTCDay();
  return new Date(
    Date.UTC(
      date.getUTCFullYear(),
      date.getUTCMonth(),
      date.getUTCDate() - (weekday - 1),
    ),
  );
}

/** The next Monday 00:00 UTC after [date]. */
export function weekEnd(date: Date): Date {
  return new Date(weekStart(date).getTime() + 7 * DAY_MS);
}

/** Calendar day in UTC, as `2026-12-03`. */
export function dayKey(date: Date): string {
  return date.toISOString().slice(0, 10);
}

/**
 * True when [key] can be the player's local date right now. Time zones run
 * from UTC-12 to UTC+14, so a local date is at most one day from UTC.
 */
export function isPlausibleLocalDay(key: string, now: Date): boolean {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(key)) {
    return false;
  }
  const parsed = Date.parse(`${key}T00:00:00Z`);
  if (Number.isNaN(parsed) || dayKey(new Date(parsed)) !== key) {
    return false;
  }
  const today = Date.parse(`${dayKey(now)}T00:00:00Z`);
  return Math.abs(parsed - today) <= DAY_MS;
}
