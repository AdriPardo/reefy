/**
 * The Monday close of the weekly leagues: settles last week's groups, then
 * seats everyone who played it in a group of the new week, in the division
 * they earned. A player who has joined the leagues once stays in them week
 * after week without having to join again. Leaving the leagues in the app
 * (leaveLeagues) or a week without rounds ends that.
 */
import { Timestamp, type Firestore } from 'firebase-admin/firestore';
import * as logger from 'firebase-functions/logger';

import {
  carriesOver,
  clampDivision,
  fillGroups,
  settleGroup,
  type CarryOverInfo,
  type Member,
} from './rules/leagues';
import { defaultName } from './rules/names';

/** Players per seating transaction. Two writes each, far under the 500 cap. */
const SEAT_BATCH = 100;
const READ_BATCH = 300;

interface SeatPlayer extends CarryOverInfo {
  name?: string;
  division?: number;
}

const groupsOf = (db: Firestore, week: string) =>
  db.collection('leagues').doc(week).collection('groups');

/** Settles [week] and seats its players in [nextWeek]. Safe to run twice. */
export async function closeLeagueWeek(
  db: Firestore,
  week: string,
  nextWeek: string,
): Promise<{ groups: number; seated: number }> {
  const groups = await settleWeek(db, week);
  const seated = await seatReturningPlayers(db, week, nextWeek);
  return { groups, seated };
}

export async function settleWeek(db: Firestore, week: string): Promise<number> {
  const players = db.collection('players');
  const open = await groupsOf(db, week).where('settled', '==', false).get();
  for (const group of open.docs) {
    const division = clampDivision(group.get('division'));
    const memberSnaps = await group.ref.collection('members').get();
    const members: Member[] = memberSnaps.docs.map((doc) => ({
      uid: doc.id,
      points: (doc.get('points') as number | undefined) ?? 0,
      updatedAt: (doc.get('updatedAt') as Timestamp | undefined)?.toMillis() ?? 0,
    }));
    const placements = settleGroup(members, division);
    const writer = db.bulkWriter();
    for (const placement of placements) {
      writer.set(players.doc(placement.uid), { division: placement.nextDivision }, { merge: true });
      writer.set(players.doc(placement.uid).collection('leagueResults').doc(week), {
        ...placement,
        week,
        groupId: group.id,
        groupSize: placements.length,
        claimed: false,
        settledAt: Timestamp.now(),
      });
    }
    writer.update(group.ref, { settled: true, settledAt: Timestamp.now() });
    await writer.close();
  }
  logger.info('week settled', { week, groups: open.size });
  return open.size;
}

/**
 * Seats in [nextWeek] every player who scored in [week]. They start with 0
 * points; their first round adds to that seat like any other.
 */
export async function seatReturningPlayers(
  db: Firestore,
  week: string,
  nextWeek: string,
): Promise<number> {
  const players = db.collection('players');
  const uids: string[] = [];
  const all = await groupsOf(db, week).get();
  for (const group of all.docs) {
    const members = await group.ref.collection('members').where('points', '>', 0).select().get();
    members.docs.forEach((doc) => uids.push(doc.id));
  }

  // Bucket by the division each player earned.
  const byDivision = new Map<number, string[]>();
  for (let i = 0; i < uids.length; i += READ_BATCH) {
    const chunk = uids.slice(i, i + READ_BATCH);
    const snaps = await db.getAll(...chunk.map((uid) => players.doc(uid)));
    snaps.forEach((snap) => {
      const player = snap.data() as SeatPlayer | undefined;
      if (!carriesOver(player, nextWeek)) return;
      const division = clampDivision(player!.division);
      const list = byDivision.get(division) ?? [];
      list.push(snap.id);
      byDivision.set(division, list);
    });
  }

  let seated = 0;
  for (const [division, list] of byDivision) {
    shuffle(list);
    for (let i = 0; i < list.length; i += SEAT_BATCH) {
      seated += await seatBatch(db, nextWeek, division, list.slice(i, i + SEAT_BATCH));
    }
  }
  logger.info('players carried over', { week, nextWeek, seated });
  return seated;
}

async function seatBatch(
  db: Firestore,
  week: string,
  division: number,
  uids: string[],
): Promise<number> {
  const players = db.collection('players');
  const openRef = db.collection('leagues').doc(week).collection('open').doc(String(division));
  return db.runTransaction(async (tx) => {
    const openSnap = await tx.get(openRef);
    const playerSnaps = await tx.getAll(...uids.map((uid) => players.doc(uid)));
    // Read again inside the transaction: a round played since the first read
    // may have seated the player already.
    const ready = playerSnaps.filter((snap) =>
      carriesOver(snap.data() as SeatPlayer | undefined, week),
    );
    if (ready.length === 0) return 0;
    const byUid = new Map(ready.map((snap) => [snap.id, snap.data() as SeatPlayer]));
    const now = Timestamp.now();
    const plan = fillGroups(
      ready.map((snap) => snap.id),
      openSnap.data() as { groupId: string; size: number } | undefined,
    );
    let last: { groupId: string; size: number } | undefined;
    for (const slot of plan) {
      let groupRef;
      if (slot.groupId) {
        groupRef = groupsOf(db, week).doc(slot.groupId);
        tx.update(groupRef, { size: slot.sizeBefore + slot.uids.length });
      } else {
        groupRef = groupsOf(db, week).doc();
        tx.set(groupRef, {
          division,
          size: slot.uids.length,
          settled: false,
          createdAt: now,
        });
      }
      for (const uid of slot.uids) {
        const player = byUid.get(uid)!;
        tx.set(groupRef.collection('members').doc(uid), {
          uid,
          name: player.name ?? defaultName(uid),
          points: 0,
          rounds: 0,
          updatedAt: now,
          carriedOver: true,
        });
        tx.set(
          players.doc(uid),
          { league: { week, groupId: groupRef.id, division } },
          { merge: true },
        );
      }
      last = { groupId: groupRef.id, size: slot.sizeBefore + slot.uids.length };
    }
    if (last) tx.set(openRef, last);
    return ready.length;
  });
}

function shuffle<T>(list: T[]): void {
  for (let i = list.length - 1; i > 0; i -= 1) {
    const j = Math.floor(Math.random() * (i + 1));
    [list[i], list[j]] = [list[j], list[i]];
  }
}
