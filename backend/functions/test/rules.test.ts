import { strict as assert } from 'node:assert';
import { describe, it } from 'node:test';

import { dayKey, isPlausibleLocalDay, weekEnd, weekKey, weekStart } from '../src/rules/calendar';
import {
  carriesOver,
  demotedCount,
  fillGroups,
  GROUP_SIZE,
  promotedCount,
  rewardFor,
  settleGroup,
} from '../src/rules/leagues';
import { checkName, defaultName } from '../src/rules/names';
import { judgeReport, parseReport, ReportError, type RunReport } from '../src/rules/scoring';
import {
  isDeadAddress,
  isInstallationId,
  leagueResultText,
  parseAddress,
  parseLanguage,
} from '../src/rules/push';

describe('calendar', () => {
  it('uses ISO weeks in UTC', () => {
    assert.equal(weekKey(new Date('2026-12-03T09:00:00Z')), '2026-W49');
    assert.equal(weekKey(new Date('2026-12-28T00:00:00Z')), '2026-W53');
    assert.equal(weekKey(new Date('2027-01-03T23:59:59Z')), '2026-W53');
    assert.equal(weekKey(new Date('2027-01-04T00:00:00Z')), '2027-W01');
    assert.equal(weekKey(new Date('2025-12-29T00:00:00Z')), '2026-W01');
  });

  it('runs weeks from Monday to Monday', () => {
    const now = new Date('2026-12-06T23:00:00Z');
    assert.equal(weekStart(now).toISOString(), '2026-11-30T00:00:00.000Z');
    assert.equal(weekEnd(now).toISOString(), '2026-12-07T00:00:00.000Z');
    assert.equal(dayKey(now), '2026-12-06');
  });

  it('accepts a local day within one day of UTC', () => {
    const now = new Date('2026-12-03T23:30:00Z');
    assert.ok(isPlausibleLocalDay('2026-12-04', now));
    assert.ok(isPlausibleLocalDay('2026-12-02', now));
    assert.ok(!isPlausibleLocalDay('2026-12-05', now));
    assert.ok(!isPlausibleLocalDay('2026-02-30', now));
    assert.ok(!isPlausibleLocalDay('hoy', now));
  });
});

const honest: RunReport = {
  mode: 'endless',
  score: 4200,
  durationSeconds: 95.5,
  objectsSorted: 140,
  perfectSorts: 40,
  bombsDodged: 3,
  bestCombo: 33,
  mistakes: 3,
};

describe('scoring', () => {
  it('accepts a normal round', () => {
    assert.deepEqual(judgeReport(honest, 100), { ok: true });
  });

  it('refuses a round longer than the server saw', () => {
    assert.deepEqual(judgeReport(honest, 60), { ok: false, reason: 'too_fast' });
  });

  it('refuses scores no sorting could give', () => {
    const report = { ...honest, score: 140 * 240 + 3 * 5 + 1 };
    assert.deepEqual(judgeReport(report, 100), { ok: false, reason: 'score_ceiling' });
  });

  it('refuses impossible sort rates and combos', () => {
    assert.equal(
      judgeReport({ ...honest, objectsSorted: 2000, perfectSorts: 0 }, 100).ok,
      false,
    );
    assert.equal(judgeReport({ ...honest, bestCombo: 141 }, 100).ok, false);
    assert.equal(judgeReport({ ...honest, perfectSorts: 141 }, 100).ok, false);
  });

  it('refuses stale run tokens', () => {
    assert.deepEqual(judgeReport(honest, 5 * 60 * 60), { ok: false, reason: 'run_expired' });
  });

  it('parses only well formed reports', () => {
    assert.deepEqual(parseReport({ ...honest, extra: 1 }), honest);
    assert.throws(() => parseReport({ ...honest, score: -1 }), ReportError);
    assert.throws(() => parseReport({ ...honest, score: 1.5 }), ReportError);
    assert.throws(() => parseReport({ ...honest, mode: 'god' }), ReportError);
    assert.throws(() => parseReport({ ...honest, mode: 'daily' }), ReportError);
    assert.equal(parseReport({ ...honest, mode: 'daily', dayKey: '2026-12-03' }).dayKey, '2026-12-03');
  });
});

describe('leagues', () => {
  const members = (points: number[]) =>
    points.map((p, i) => ({ uid: `u${i}`, points: p, updatedAt: i }));

  it('promotes the top fifth and demotes the bottom sixth', () => {
    const placements = settleGroup(members(Array.from({ length: 30 }, (_, i) => 1000 - i)), 2);
    assert.equal(placements.filter((p) => p.outcome === 'up').length, 6);
    assert.equal(placements.filter((p) => p.outcome === 'down').length, 5);
    assert.equal(placements[0].nextDivision, 3);
    assert.equal(placements[29].nextDivision, 1);
  });

  it('never leaves the division range', () => {
    assert.equal(promotedCount(30, 5), 0);
    assert.equal(demotedCount(30, 0), 0);
    assert.equal(demotedCount(9, 3), 0);
    assert.equal(promotedCount(1, 0), 0);
    assert.equal(promotedCount(2, 0), 1);
  });

  it('ranks by points, then by who got there first, and skips idle members', () => {
    const placements = settleGroup(
      [
        { uid: 'late', points: 500, updatedAt: 20 },
        { uid: 'early', points: 500, updatedAt: 10 },
        { uid: 'idle', points: 0, updatedAt: 0 },
      ],
      0,
    );
    assert.deepEqual(placements.map((p) => p.uid), ['early', 'late']);
    assert.equal(placements[0].rank, 1);
  });

  it('pays more in higher divisions', () => {
    assert.equal(rewardFor(1, 0, 'up'), 550);
    assert.ok(rewardFor(1, 5, 'stay') > rewardFor(1, 0, 'up'));
    assert.equal(rewardFor(20, 0, 'stay'), 30);
  });
});

describe('names', () => {
  it('accepts normal names and trims spaces', () => {
    assert.deepEqual(checkName('  Adri   Pro '), { ok: true, name: 'Adri Pro' });
    assert.equal(checkName('Peña_77').ok, true);
  });

  it('refuses bad words, odd characters and bad lengths', () => {
    assert.equal(checkName('ab').ok, false);
    assert.equal(checkName('x'.repeat(17)).ok, false);
    assert.equal(checkName('hola<script>').ok, false);
    assert.equal(checkName('M1erd4 man').ok, false);
    assert.equal(checkName(42).ok, false);
  });

  it('gives a stable default name', () => {
    assert.equal(defaultName('abc'), defaultName('abc'));
    assert.match(defaultName('abc'), /^Diver \d{4}$/);
    assert.equal(checkName(defaultName('abc')).ok, true);
  });
});

describe('push', () => {
  it('tells FIDs from classic tokens', () => {
    assert.ok(isInstallationId('cKx9-AbCdEfGhIjKlMnOpQ'));
    assert.ok(!isInstallationId('cKx9-AbCdEfGhIjKlMnOpQ:APA91bHPRgkF3JUikC4ENAHEeMrd41Zxv3hVZjC9KtT8OvPVGJ-hQMRKRrZuJAEcl7B338qju59zJMjw2DELjzEvxwYv7hH5Ynpc1ODQ0aT4U4OFEeBCWmPpY'));
  });

  it('checks addresses and languages', () => {
    assert.equal(parseAddress(null), null);
    assert.equal(parseAddress('cKx9-AbCdEfGhIjKlMnOpQ'), 'cKx9-AbCdEfGhIjKlMnOpQ');
    assert.throws(() => parseAddress('short'));
    assert.throws(() => parseAddress('has spaces in it, which no token has'));
    assert.equal(parseLanguage('es'), 'es');
    assert.equal(parseLanguage('fr'), 'en');
  });

  it('writes the Monday league message', () => {
    const up = leagueResultText({ rank: 2, outcome: 'up', nextDivision: 2, rewardCoins: 300 }, 'es');
    assert.equal(up.title, '¡Subes a Oro! 🏆');
    assert.match(up.body, /puesto 2.*300 monedas/);
    const stay = leagueResultText({ rank: 14, outcome: 'stay', nextDivision: 0, rewardCoins: 0 }, 'en');
    assert.equal(stay.title, 'You finished #14 in your league');
    assert.doesNotMatch(stay.body, /coins/);
  });

  it('drops only addresses that are gone for good', () => {
    assert.ok(isDeadAddress('messaging/registration-token-not-registered'));
    assert.ok(!isDeadAddress('messaging/internal-error'));
    assert.ok(!isDeadAddress(undefined));
  });
});

describe('league carry-over', () => {
  it('keeps players in the leagues week after week', () => {
    assert.equal(carriesOver({ league: { week: '2026-W49' } }, '2026-W50'), true);
    assert.equal(carriesOver({ leagueAuto: true }, '2026-W50'), true);
  });

  it('stops after leaving, for banned players and once seated', () => {
    assert.equal(carriesOver({ leagueAuto: false }, '2026-W50'), false);
    assert.equal(carriesOver({ banned: true }, '2026-W50'), false);
    assert.equal(carriesOver({ league: { week: '2026-W50' } }, '2026-W50'), false);
    assert.equal(carriesOver(undefined, '2026-W50'), false);
  });

  it('tops up the open group, then opens full ones', () => {
    const uids = Array.from({ length: 70 }, (_, i) => `p${i}`);
    const plan = fillGroups(uids, { groupId: 'g1', size: 25 });
    assert.deepEqual(
      plan.map((slot) => [slot.groupId, slot.uids.length, slot.sizeBefore]),
      [
        ['g1', 5, 25],
        [null, GROUP_SIZE, 0],
        [null, GROUP_SIZE, 0],
        [null, 5, 0],
      ],
    );
    assert.equal(plan.flatMap((slot) => slot.uids).length, 70);
    assert.deepEqual(fillGroups(['a'], { groupId: 'g', size: GROUP_SIZE }).map((s) => s.groupId), [null]);
    assert.deepEqual(fillGroups([], undefined), []);
  });
});
