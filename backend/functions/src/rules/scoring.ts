/**
 * Anti-cheat checks for one finished round.
 *
 * The game runs on the phone, so the server cannot replay it. These checks
 * only reject results the game cannot produce. They mirror the scoring rules
 * in lib/rules/round.dart and lib/rules/round_config.dart, and
 * test/online_rules_test.dart fails if those rules outgrow these limits.
 */

export type GameMode = 'endless' | 'daily';

export interface RunReport {
  mode: GameMode;
  score: number;
  durationSeconds: number;
  objectsSorted: number;
  perfectSorts: number;
  bombsDodged: number;
  bestCombo: number;
  mistakes: number;
  /** The player's local date. Only for the daily run. */
  dayKey?: string;
}

export const LIMITS = {
  /**
   * Most points one bite can give: (10 base + 5 big bite) x2 golden
   * x2 frenzy bite of a bigger fish x4 combo x2 fever.
   */
  maxPointsPerSort: 480,
  dodgePoints: 5,
  /** Bites per playing second, with shoals of up to five and some slack. */
  maxSortsPerSecond: 16,
  /** A round longer than this is not believed. */
  maxDurationSeconds: 3 * 60 * 60,
  /** Clock difference allowed between phone and server, in seconds. */
  clockSlackSeconds: 5,
  /** A run token is only good for this long. */
  maxRunAgeSeconds: 4 * 60 * 60,
  maxScore: 50_000_000,
} as const;

export class ReportError extends Error {}

function wholeNumber(raw: Record<string, unknown>, key: string, max: number): number {
  const value = raw[key];
  if (typeof value !== 'number' || !Number.isInteger(value) || value < 0 || value > max) {
    throw new ReportError(`${key} must be a whole number from 0 to ${max}`);
  }
  return value;
}

/** Reads a report from untrusted input. Throws [ReportError] when malformed. */
export function parseReport(raw: unknown): RunReport {
  if (typeof raw !== 'object' || raw === null) {
    throw new ReportError('report must be an object');
  }
  const data = raw as Record<string, unknown>;
  const mode = data.mode;
  if (mode !== 'endless' && mode !== 'daily') {
    throw new ReportError('mode must be endless or daily');
  }
  const duration = data.durationSeconds;
  if (
    typeof duration !== 'number' ||
    !Number.isFinite(duration) ||
    duration < 0 ||
    duration > LIMITS.maxDurationSeconds
  ) {
    throw new ReportError('durationSeconds out of range');
  }
  const report: RunReport = {
    mode,
    score: wholeNumber(data, 'score', LIMITS.maxScore),
    durationSeconds: duration,
    objectsSorted: wholeNumber(data, 'objectsSorted', 1_000_000),
    perfectSorts: wholeNumber(data, 'perfectSorts', 1_000_000),
    bombsDodged: wholeNumber(data, 'bombsDodged', 1_000_000),
    bestCombo: wholeNumber(data, 'bestCombo', 1_000_000),
    mistakes: wholeNumber(data, 'mistakes', 1_000_000),
  };
  if (mode === 'daily') {
    if (typeof data.dayKey !== 'string') {
      throw new ReportError('dayKey is required for the daily run');
    }
    report.dayKey = data.dayKey;
  }
  return report;
}

export type Verdict = { ok: true } | { ok: false; reason: string };

/**
 * Decides whether [report] could come from a real round that started
 * [serverSeconds] ago by the server clock.
 */
export function judgeReport(report: RunReport, serverSeconds: number): Verdict {
  if (serverSeconds > LIMITS.maxRunAgeSeconds) {
    return { ok: false, reason: 'run_expired' };
  }
  if (report.durationSeconds > serverSeconds + LIMITS.clockSlackSeconds) {
    return { ok: false, reason: 'too_fast' };
  }
  if (report.perfectSorts > report.objectsSorted) {
    return { ok: false, reason: 'perfect_over_sorted' };
  }
  if (report.bestCombo > report.objectsSorted) {
    return { ok: false, reason: 'combo_over_sorted' };
  }
  const sortCeiling = 3 + report.durationSeconds * LIMITS.maxSortsPerSecond;
  if (report.objectsSorted > sortCeiling) {
    return { ok: false, reason: 'sort_rate' };
  }
  const scoreCeiling =
    report.objectsSorted * LIMITS.maxPointsPerSort +
    report.bombsDodged * LIMITS.dodgePoints;
  if (report.score > scoreCeiling) {
    return { ok: false, reason: 'score_ceiling' };
  }
  return { ok: true };
}
