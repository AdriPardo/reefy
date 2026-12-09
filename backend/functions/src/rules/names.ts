/** Public player names on boards and leagues. */

export const NAME_MIN = 3;
export const NAME_MAX = 16;

// Short list of words nobody should see on a board. Matching ignores case,
// accents, spaces and common digit swaps. Extend it from the console reports.
const BLOCKED = [
  'puta', 'puto', 'polla', 'coño', 'cono', 'maricon', 'mierda', 'nazi',
  'hitler', 'fuck', 'shit', 'bitch', 'cunt', 'nigg', 'fag', 'whore',
  'admin', 'moderador', 'moderator', 'sudaca', 'retrasad', 'retard',
];

function fold(text: string): string {
  return text
    .toLowerCase()
    .normalize('NFD')
    .replace(/[̀-ͯ]/g, '')
    .replace(/0/g, 'o')
    .replace(/1/g, 'i')
    .replace(/3/g, 'e')
    .replace(/4/g, 'a')
    .replace(/5/g, 's')
    .replace(/[^a-zñ]/g, '');
}

export type NameCheck = { ok: true; name: string } | { ok: false; reason: string };

/** Trims and checks a name a player typed. */
export function checkName(raw: unknown): NameCheck {
  if (typeof raw !== 'string') {
    return { ok: false, reason: 'invalid' };
  }
  const name = raw.trim().replace(/\s+/g, ' ');
  if (name.length < NAME_MIN || name.length > NAME_MAX) {
    return { ok: false, reason: 'length' };
  }
  if (!/^[\p{L}\p{N} _.-]+$/u.test(name)) {
    return { ok: false, reason: 'characters' };
  }
  const folded = fold(name);
  if (BLOCKED.some((word) => folded.includes(fold(word)))) {
    return { ok: false, reason: 'blocked' };
  }
  return { ok: true, name };
}

/** Name before the player picks one, stable for a given uid. */
export function defaultName(uid: string): string {
  let hash = 0;
  for (const char of uid) {
    hash = (hash * 31 + char.charCodeAt(0)) >>> 0;
  }
  return `Diver ${String(hash % 10000).padStart(4, '0')}`;
}
