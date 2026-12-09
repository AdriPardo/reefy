/**
 * Words and targets for server pushes. Pure, so tests cover them without
 * Firebase.
 */
import { DIVISIONS, type Outcome } from './leagues';

export type Language = 'es' | 'en';

/** What the app sends with setPushToken. */
export interface PushTarget {
  /** Firebase Installation ID (22 characters) or a classic FCM token. */
  address: string;
  language: Language;
}

export function parseLanguage(value: unknown): Language {
  return value === 'es' ? 'es' : 'en';
}

/**
 * Checks an address from the app. Null clears it. Anything else that is not a
 * plausible id throws.
 */
export function parseAddress(value: unknown): string | null {
  if (value === null || value === undefined) {
    return null;
  }
  if (typeof value !== 'string' || !/^[A-Za-z0-9_:\-]{20,4096}$/.test(value)) {
    throw new Error('address');
  }
  return value;
}

/** A Firebase Installation ID; longer strings are classic FCM tokens. */
export function isInstallationId(address: string): boolean {
  return /^[A-Za-z0-9_-]{22}$/.test(address);
}

const DIVISION_NAMES: Record<Language, readonly string[]> = {
  es: ['Bronce', 'Plata', 'Oro', 'Zafiro', 'Rubí', 'Diamante'],
  en: ['Bronze', 'Silver', 'Gold', 'Sapphire', 'Ruby', 'Diamond'],
};

export interface LeagueNews {
  rank: number;
  outcome: Outcome;
  nextDivision: number;
  rewardCoins: number;
}

export interface PushText {
  title: string;
  body: string;
}

/** The Monday message about last week's league. */
export function leagueResultText(news: LeagueNews, language: Language): PushText {
  const division =
    DIVISION_NAMES[language][Math.max(0, Math.min(news.nextDivision, DIVISIONS.length - 1))];
  const coins = news.rewardCoins;
  if (language === 'es') {
    const title =
      news.outcome === 'up'
        ? `¡Subes a ${division}! 🏆`
        : news.outcome === 'down'
          ? `Bajas a ${division}`
          : `Puesto ${news.rank} en la liga`;
    const body =
      coins > 0
        ? `Quedaste en el puesto ${news.rank}. Entra a recoger tus ${coins} monedas.`
        : `Quedaste en el puesto ${news.rank}. Una nueva semana empieza: ¡a por ello!`;
    return { title, body };
  }
  const title =
    news.outcome === 'up'
      ? `Promoted to ${division}! 🏆`
      : news.outcome === 'down'
        ? `Down to ${division}`
        : `You finished #${news.rank} in your league`;
  const body =
    coins > 0
      ? `You placed #${news.rank}. Open the game to collect ${coins} coins.`
      : `You placed #${news.rank}. A new week starts now. Go for it!`;
  return { title, body };
}

/** Error codes that mean the address will never work again. */
export function isDeadAddress(code: string | undefined): boolean {
  return (
    code === 'messaging/registration-token-not-registered' ||
    code === 'messaging/invalid-registration-token'
  );
}
