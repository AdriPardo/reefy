/**
 * Weekly leagues: groups of up to [GROUP_SIZE] players in the same division.
 * League points are the sum of the scores of the week's rounds.
 */

export const DIVISIONS = [
  'bronze',
  'silver',
  'gold',
  'sapphire',
  'ruby',
  'diamond',
] as const;

export const TOP_DIVISION = DIVISIONS.length - 1;
export const GROUP_SIZE = 30;

export type Outcome = 'up' | 'stay' | 'down';

export interface Member {
  uid: string;
  points: number;
  /** Milliseconds when the member last scored. Earlier wins a tie. */
  updatedAt: number;
}

export interface Placement {
  uid: string;
  rank: number;
  points: number;
  outcome: Outcome;
  division: number;
  nextDivision: number;
  rewardCoins: number;
}

export function clampDivision(value: unknown): number {
  if (typeof value !== 'number' || !Number.isInteger(value)) {
    return 0;
  }
  return Math.min(Math.max(value, 0), TOP_DIVISION);
}

/** How many of a group of [size] move up from [division]. */
export function promotedCount(size: number, division: number): number {
  if (division >= TOP_DIVISION || size < 2) {
    return 0;
  }
  return Math.max(1, Math.floor(size / 5));
}

/** How many of a group of [size] move down from [division]. */
export function demotedCount(size: number, division: number): number {
  if (division <= 0 || size < 10) {
    return 0;
  }
  return Math.floor(size / 6);
}

/** Coins for finishing [rank] (1-based) in [division]. Higher divisions pay more. */
export function rewardFor(rank: number, division: number, outcome: Outcome): number {
  let base = 0;
  if (rank === 1) base = 400;
  else if (rank === 2) base = 300;
  else if (rank === 3) base = 200;
  else if (rank <= 10) base = 80;
  else base = 30;
  if (outcome === 'up') base += 150;
  const scaled = base * (1 + division * 0.5);
  return Math.round(scaled / 10) * 10;
}

/** Final standings of one group. */
export function settleGroup(members: Member[], division: number): Placement[] {
  const ranked = [...members]
    .filter((m) => m.points > 0)
    .sort((a, b) => b.points - a.points || a.updatedAt - b.updatedAt);
  const size = ranked.length;
  const up = promotedCount(size, division);
  const down = demotedCount(size, division);
  return ranked.map((member, index) => {
    const rank = index + 1;
    let outcome: Outcome = 'stay';
    if (rank <= up) outcome = 'up';
    else if (rank > size - down) outcome = 'down';
    const nextDivision =
      outcome === 'up' ? division + 1 : outcome === 'down' ? division - 1 : division;
    return {
      uid: member.uid,
      rank,
      points: member.points,
      outcome,
      division,
      nextDivision,
      rewardCoins: rewardFor(rank, division, outcome),
    };
  });
}

/** What the week close reads from a player record. */
export interface CarryOverInfo {
  banned?: boolean;
  /** False after the player left the leagues in the app. */
  leagueAuto?: boolean;
  league?: { week?: string };
}

/**
 * True when a player who finished a week should start [nextWeek] already in a
 * group, without having to play first. Not after they left the leagues, not
 * when banned, and not twice.
 */
export function carriesOver(player: CarryOverInfo | undefined, nextWeek: string): boolean {
  if (!player) return false;
  if (player.banned === true || player.leagueAuto === false) return false;
  return player.league?.week !== nextWeek;
}

/** Puts [players] into groups of [GROUP_SIZE], topping up [open] first. */
export function fillGroups(
  players: string[],
  open: { groupId: string; size: number } | undefined,
): { groupId: string | null; uids: string[]; sizeBefore: number }[] {
  const out: { groupId: string | null; uids: string[]; sizeBefore: number }[] = [];
  let index = 0;
  if (open && open.size < GROUP_SIZE && players.length > 0) {
    const take = Math.min(GROUP_SIZE - open.size, players.length);
    out.push({ groupId: open.groupId, uids: players.slice(0, take), sizeBefore: open.size });
    index = take;
  }
  while (index < players.length) {
    out.push({ groupId: null, uids: players.slice(index, index + GROUP_SIZE), sizeBefore: 0 });
    index += GROUP_SIZE;
  }
  return out;
}
