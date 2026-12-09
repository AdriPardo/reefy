/**
 * REEFY backend: global boards, weekly leagues, league pushes and account
 * tools.
 *
 * Every write to boards and leagues goes through these functions. The
 * Firestore rules let the app read boards and its own player data, and write
 * only its own cloud save.
 */
import { initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getMessaging, type Message } from 'firebase-admin/messaging';
import {
  FieldValue,
  getFirestore,
  Timestamp,
  type DocumentReference,
  type Transaction,
} from 'firebase-admin/firestore';
import { defineBoolean } from 'firebase-functions/params';
import { setGlobalOptions } from 'firebase-functions/v2';
import {
  HttpsError,
  onCall,
  type CallableRequest,
} from 'firebase-functions/v2/https';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import * as logger from 'firebase-functions/logger';

import { dayKey, isPlausibleLocalDay, weekEnd, weekKey } from './rules/calendar';
import {
  clampDivision,
  GROUP_SIZE,
} from './rules/leagues';
import { checkName, defaultName } from './rules/names';
import {
  isDeadAddress,
  isInstallationId,
  leagueResultText,
  parseAddress,
  parseLanguage,
  type Language,
} from './rules/push';
import { judgeReport, LIMITS, parseReport, ReportError } from './rules/scoring';
import { closeLeagueWeek } from './week_close';

initializeApp();
const db = getFirestore();

const REGION = 'europe-west1';
setGlobalOptions({ region: REGION, maxInstances: 10 });

/**
 * Turn on once App Check is registered for both apps (see
 * docs/online-setup.md). Until then calls without a token are still served,
 * and accepted rounds are marked `appVerified: false`.
 */
const enforceAppCheck = defineBoolean('ENFORCE_APP_CHECK', { default: false });

/** Fewer seconds than this between two round starts is refused. */
const MIN_SECONDS_BETWEEN_RUNS = 2;
/** Most rounds a player can submit in one UTC day. */
const MAX_RUNS_PER_DAY = 600;

type Board = 'alltime' | 'week' | 'daily';

function boardId(board: Board, key: string): string {
  return board === 'alltime' ? 'alltime' : `${board}-${key}`;
}

interface PlayerDoc {
  name?: string;
  division?: number;
  banned?: boolean;
  lastRunAt?: Timestamp;
  runsDay?: string;
  runsToday?: number;
  league?: { week: string; groupId: string; division: number };
  /**
   * False after the player left the leagues in the app: the week close no
   * longer seats them in the next week. Their next round sets it back.
   */
  leagueAuto?: boolean;
  /** Where to send league news. Only set after the player allowed it. */
  push?: { address: string; language: Language; updatedAt: Timestamp };
}

function requireUser(request: CallableRequest): string {
  const uid = request.auth?.uid;
  if (!uid) {
    throw new HttpsError('unauthenticated', 'Sign in first.');
  }
  if (enforceAppCheck.value() && !request.app) {
    throw new HttpsError('failed-precondition', 'App Check token missing.');
  }
  return uid;
}

const players = () => db.collection('players');
const entry = (board: string, uid: string) =>
  db.collection('leaderboards').doc(board).collection('entries').doc(uid);
const groups = (week: string) =>
  db.collection('leagues').doc(week).collection('groups');

/** Starts a round. The token proves later that the round took real time. */
export const startRun = onCall(async (request) => {
  const uid = requireUser(request);
  const mode = (request.data as { mode?: unknown } | null)?.mode;
  if (mode !== 'endless' && mode !== 'daily') {
    throw new HttpsError('invalid-argument', 'Unknown mode.');
  }
  const now = Timestamp.now();
  const today = dayKey(now.toDate());
  const run = db.collection('runs').doc();
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(players().doc(uid));
    const player = (snap.data() ?? {}) as PlayerDoc;
    const last = player.lastRunAt?.toMillis() ?? 0;
    if (now.toMillis() - last < MIN_SECONDS_BETWEEN_RUNS * 1000) {
      throw new HttpsError('resource-exhausted', 'Too many rounds.');
    }
    const count = player.runsDay === today ? (player.runsToday ?? 0) : 0;
    if (count >= MAX_RUNS_PER_DAY) {
      throw new HttpsError('resource-exhausted', 'Daily limit reached.');
    }
    if (!snap.exists) {
      tx.set(players().doc(uid), {
        name: defaultName(uid),
        division: 0,
        createdAt: now,
      });
    }
    tx.set(
      players().doc(uid),
      { lastRunAt: now, runsDay: today, runsToday: count + 1 },
      { merge: true },
    );
    tx.set(run, {
      uid,
      mode,
      startedAt: now,
      used: false,
      // Same lifetime as LIMITS.maxRunAgeSeconds. The Firestore TTL policy
      // on `runs.expireAt` deletes the token after that.
      expireAt: Timestamp.fromMillis(now.toMillis() + LIMITS.maxRunAgeSeconds * 1000),
    });
  });
  return { runId: run.id };
});

/** Finishes a round: checks it, then updates the boards and the league. */
export const submitRun = onCall(async (request) => {
  const uid = requireUser(request);
  const data = (request.data ?? {}) as Record<string, unknown>;
  const runId = data.runId;
  if (typeof runId !== 'string' || runId.length === 0 || runId.length > 64) {
    throw new HttpsError('invalid-argument', 'runId missing.');
  }
  let report;
  try {
    report = parseReport(data.report);
  } catch (error) {
    if (error instanceof ReportError) {
      throw new HttpsError('invalid-argument', error.message);
    }
    throw error;
  }
  const now = Timestamp.now();
  const nowDate = now.toDate();
  const week = weekKey(nowDate);
  const appVerified = request.app !== undefined;

  return db.runTransaction(async (tx) => {
    const runRef = db.collection('runs').doc(runId);
    const playerRef = players().doc(uid);
    const [runSnap, playerSnap] = await Promise.all([tx.get(runRef), tx.get(playerRef)]);
    const run = runSnap.data();
    if (!run || run.uid !== uid) {
      throw new HttpsError('not-found', 'Unknown run.');
    }
    if (run.used) {
      throw new HttpsError('already-exists', 'Run already submitted.');
    }
    if (run.mode !== report.mode) {
      throw new HttpsError('invalid-argument', 'Mode does not match the run.');
    }

    const elapsed = (now.toMillis() - (run.startedAt as Timestamp).toMillis()) / 1000;
    let verdict = judgeReport(report, elapsed);
    if (verdict.ok && report.dayKey !== undefined && !isPlausibleLocalDay(report.dayKey, nowDate)) {
      verdict = { ok: false, reason: 'day_key' };
    }
    if (!verdict.ok) {
      tx.update(runRef, { used: true });
      tx.set(db.collection('flags').doc(), {
        uid,
        runId,
        reason: verdict.reason,
        report,
        elapsed,
        appVerified,
        at: now,
      });
      logger.warn('run refused', { uid, reason: verdict.reason });
      return { accepted: false, reason: verdict.reason };
    }

    const player = (playerSnap.data() ?? {}) as PlayerDoc;
    if (player.banned) {
      // Shadow ban: the app sees success, the boards see nothing.
      tx.update(runRef, { used: true });
      return { accepted: true, week, weekEndsAt: weekEnd(nowDate).getTime() };
    }
    const name = player.name ?? defaultName(uid);
    const division = clampDivision(player.division);

    const boards = [boardId('alltime', ''), boardId('week', week)];
    if (report.mode === 'daily' && report.dayKey) {
      boards.push(boardId('daily', report.dayKey));
    }
    const entryRefs = boards.map((board) => entry(board, uid));
    const entrySnaps = await Promise.all(entryRefs.map((ref) => tx.get(ref)));

    // League seat for this week.
    let groupId: string | undefined =
      player.league?.week === week ? player.league.groupId : undefined;
    let leagueDivision = player.league?.week === week ? player.league.division : division;
    let openRef: DocumentReference | undefined;
    let openGroup: { groupId: string; size: number } | undefined;
    if (!groupId) {
      openRef = db.collection('leagues').doc(week).collection('open').doc(String(division));
      const openSnap = await tx.get(openRef);
      openGroup = openSnap.data() as { groupId: string; size: number } | undefined;
    }
    let memberRef: DocumentReference | undefined;
    let memberPoints = 0;
    let memberRounds = 0;
    if (groupId) {
      memberRef = groups(week).doc(groupId).collection('members').doc(uid);
      const memberSnap = await tx.get(memberRef);
      memberPoints = (memberSnap.get('points') as number | undefined) ?? 0;
      memberRounds = (memberSnap.get('rounds') as number | undefined) ?? 0;
    }

    // Writes start here. Firestore wants every read first.
    tx.update(runRef, { used: true });
    const bests: Record<string, number> = {};
    entrySnaps.forEach((snap, index) => {
      const previous = (snap.get('score') as number | undefined) ?? 0;
      bests[boards[index]] = Math.max(previous, report.score);
      if (report.score > previous) {
        tx.set(entryRefs[index], {
          uid,
          name,
          score: report.score,
          division,
          updatedAt: now,
        });
      }
    });

    if (!groupId) {
      leagueDivision = division;
      if (openGroup && openGroup.size < GROUP_SIZE) {
        groupId = openGroup.groupId;
        tx.update(groups(week).doc(groupId), { size: FieldValue.increment(1) });
        tx.set(openRef!, { groupId, size: openGroup.size + 1 });
      } else {
        const group = groups(week).doc();
        groupId = group.id;
        tx.set(group, { division, size: 1, settled: false, createdAt: now });
        tx.set(openRef!, { groupId, size: 1 });
      }
      memberRef = groups(week).doc(groupId).collection('members').doc(uid);
      tx.set(playerRef, { league: { week, groupId, division } }, { merge: true });
    }
    if (player.leagueAuto === false) {
      // Rounds are only sent while the player is in the leagues.
      tx.set(playerRef, { leagueAuto: true }, { merge: true });
    }
    memberPoints += report.score;
    memberRounds += 1;
    tx.set(memberRef!, {
      uid,
      name,
      points: memberPoints,
      rounds: memberRounds,
      updatedAt: now,
    });

    return {
      accepted: true,
      appVerified,
      week,
      weekEndsAt: weekEnd(nowDate).getTime(),
      best: bests[boards[0]],
      weekBest: bests[boards[1]],
      league: { groupId, division: leagueDivision, points: memberPoints },
    };
  });
});

/** Sets the public name. Boards show it from the next round on. */
export const setName = onCall(async (request) => {
  const uid = requireUser(request);
  const check = checkName((request.data as { name?: unknown } | null)?.name);
  if (!check.ok) {
    throw new HttpsError('invalid-argument', check.reason);
  }
  const week = weekKey(new Date());
  await db.runTransaction(async (tx: Transaction) => {
    const snap = await tx.get(players().doc(uid));
    const league = (snap.data() as PlayerDoc | undefined)?.league;
    const refs = [entry('alltime', uid), entry(boardId('week', week), uid)];
    const existing = await Promise.all(refs.map((ref) => tx.get(ref)));
    let member: DocumentReference | undefined;
    if (league?.week === week) {
      member = groups(week).doc(league.groupId).collection('members').doc(uid);
    }
    tx.set(players().doc(uid), { name: check.name }, { merge: true });
    existing.forEach((doc, i) => {
      if (doc.exists) tx.update(refs[i], { name: check.name });
    });
    if (member) tx.set(member, { name: check.name }, { merge: true });
  });
  return { name: check.name };
});

/**
 * Stores or clears where this player's phone gets pushes. The app calls it
 * only after the player allowed notifications, and with null when they turn
 * them off.
 */
export const setPushToken = onCall(async (request) => {
  const uid = requireUser(request);
  const data = (request.data ?? {}) as { token?: unknown; language?: unknown };
  let address: string | null;
  try {
    address = parseAddress(data.token);
  } catch {
    throw new HttpsError('invalid-argument', 'token is not valid.');
  }
  if (address === null) {
    await players().doc(uid).set({ push: FieldValue.delete() }, { merge: true });
    return { stored: false };
  }
  await players().doc(uid).set(
    {
      push: {
        address,
        language: parseLanguage(data.language),
        updatedAt: Timestamp.now(),
      },
    },
    { merge: true },
  );
  return { stored: true };
});

/**
 * The player left the leagues in the app. Stops the automatic seat in next
 * week's group, and frees this week's seat if no round counted in it yet.
 */
export const leaveLeagues = onCall(async (request) => {
  const uid = requireUser(request);
  const week = weekKey(new Date());
  const playerRef = players().doc(uid);
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(playerRef);
    const league = (snap.data() as PlayerDoc | undefined)?.league;
    let freed = false;
    if (league?.week === week) {
      const memberRef = groups(week).doc(league.groupId).collection('members').doc(uid);
      const member = await tx.get(memberRef);
      if (!member.exists || ((member.get('points') as number | undefined) ?? 0) === 0) {
        tx.delete(memberRef);
        tx.set(playerRef, { league: FieldValue.delete() }, { merge: true });
        freed = true;
      }
    }
    tx.set(playerRef, { leagueAuto: false }, { merge: true });
    return { left: true, freed };
  });
});

/** Pays a finished week once. The app adds the coins to the local save. */
export const claimLeagueResult = onCall(async (request) => {
  const uid = requireUser(request);
  const week = (request.data as { week?: unknown } | null)?.week;
  if (typeof week !== 'string' || !/^\d{4}-W\d{2}$/.test(week)) {
    throw new HttpsError('invalid-argument', 'week missing.');
  }
  const ref = players().doc(uid).collection('leagueResults').doc(week);
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) {
      throw new HttpsError('not-found', 'No result for that week.');
    }
    if (snap.get('claimed') === true) {
      return { coins: 0 };
    }
    tx.update(ref, { claimed: true, claimedAt: Timestamp.now() });
    return { coins: (snap.get('rewardCoins') as number | undefined) ?? 0 };
  });
});

/**
 * Deletes the account and everything the server keeps about it, as the App
 * Store asks of apps that let players create an account.
 */
export const deleteAccount = onCall(async (request) => {
  const uid = requireUser(request);
  const writer = db.bulkWriter();
  const [entries, members, flagged] = await Promise.all([
    db.collectionGroup('entries').where('uid', '==', uid).get(),
    db.collectionGroup('members').where('uid', '==', uid).get(),
    db.collection('flags').where('uid', '==', uid).get(),
  ]);
  entries.docs.forEach((doc) => writer.delete(doc.ref));
  members.docs.forEach((doc) => writer.delete(doc.ref));
  flagged.docs.forEach((doc) => writer.delete(doc.ref));
  writer.delete(db.collection('saves').doc(uid));
  await writer.close();
  await db.recursiveDelete(players().doc(uid));
  await getAuth().deleteUser(uid);
  return { deleted: true };
});

/**
 * Closes last week's leagues every Monday: ranks, divisions and rewards, then
 * seats last week's players in this week's groups (see week_close.ts).
 */
export const closeWeek = onSchedule(
  { schedule: '5 0 * * 1', timeZone: 'Etc/UTC', timeoutSeconds: 540 },
  async () => {
    const yesterday = new Date(Date.now() - 24 * 60 * 60 * 1000);
    await closeLeagueWeek(db, weekKey(yesterday), weekKey(weekEnd(yesterday)));
  },
);

/**
 * Monday 09:00 UTC (10:00 in Spain), after closeWeek: tells each player with
 * notifications on how last week went. Not at midnight, when the week closes.
 */
export const notifyLeagueResults = onSchedule(
  { schedule: '0 9 * * 1', timeZone: 'Etc/UTC', timeoutSeconds: 540 },
  async () => {
    const week = weekKey(new Date(Date.now() - 24 * 60 * 60 * 1000));
    await sendLeagueResults(week);
  },
);

const PUSH_BATCH = 100;

async function sendLeagueResults(week: string): Promise<number> {
  const settled = await groups(week).where('settled', '==', true).get();
  const uids: string[] = [];
  for (const group of settled.docs) {
    const members = await group.ref.collection('members').select().get();
    members.docs.forEach((doc) => uids.push(doc.id));
  }
  let sent = 0;
  for (let i = 0; i < uids.length; i += PUSH_BATCH) {
    const chunk = uids.slice(i, i + PUSH_BATCH);
    const playerSnaps = await db.getAll(...chunk.map((uid) => players().doc(uid)));
    const withPush = playerSnaps.filter((snap) => {
      const push = (snap.data() as PlayerDoc | undefined)?.push;
      return typeof push?.address === 'string';
    });
    if (withPush.length === 0) continue;
    const resultSnaps = await db.getAll(
      ...withPush.map((snap) => snap.ref.collection('leagueResults').doc(week)),
    );
    const outgoing: { uid: string; result: DocumentReference; message: Message }[] = [];
    withPush.forEach((snap, index) => {
      const result = resultSnaps[index];
      if (!result.exists || result.get('claimed') === true || result.get('notified') === true) {
        return;
      }
      const push = (snap.data() as PlayerDoc).push!;
      const text = leagueResultText(
        {
          rank: (result.get('rank') as number | undefined) ?? 0,
          outcome: (result.get('outcome') as 'up' | 'stay' | 'down' | undefined) ?? 'stay',
          nextDivision: (result.get('nextDivision') as number | undefined) ?? 0,
          rewardCoins: (result.get('rewardCoins') as number | undefined) ?? 0,
        },
        push.language,
      );
      const base = {
        notification: text,
        data: { route: 'rankings' },
        android: { notification: { channelId: 'reefy_reminders' } },
        apns: { payload: { aps: { sound: 'default' } } },
      };
      const message: Message = isInstallationId(push.address)
        ? { ...base, fid: push.address }
        : { ...base, token: push.address };
      outgoing.push({ uid: snap.id, result: result.ref, message });
    });
    if (outgoing.length === 0) continue;
    const response = await getMessaging().sendEach(outgoing.map((item) => item.message));
    const writer = db.bulkWriter();
    response.responses.forEach((reply, index) => {
      const item = outgoing[index];
      if (reply.success) {
        sent += 1;
        writer.update(item.result, { notified: true });
      } else if (isDeadAddress(reply.error?.code)) {
        writer.set(players().doc(item.uid), { push: FieldValue.delete() }, { merge: true });
      }
    });
    await writer.close();
  }
  logger.info('league results pushed', { week, sent });
  return sent;
}
