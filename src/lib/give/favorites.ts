// Favorite causes (a shortlist kept on this device) and "open the wallet with
// this cause" links. Neither can pay anyone: money only follows the single
// saved Give recipient, which needs the owner's signed, approved action.
import type { Charity } from "./charities";

export const FAVORITES_KEY = "nectargive.give.favorites";
export const PENDING_LINK_KEY = "nectargive.give.link";
export const MAX_FAVORITES = 12;

const same = (a: string, b: string) => a.toUpperCase() === b.toUpperCase();

/** Clean a stored list: strings only, no repeats (any letter case), capped. */
export function normalizeFavorites(raw: unknown): string[] {
  if (!Array.isArray(raw)) return [];
  const out: string[] = [];
  for (const v of raw) {
    if (typeof v !== "string" || !v || v.length > 64 || out.some((x) => same(x, v))) continue;
    out.push(v);
    if (out.length >= MAX_FAVORITES) break;
  }
  return out;
}

export function addFavorite(list: string[], code: string): string[] {
  return normalizeFavorites([...list, code]);
}

export function removeFavorite(list: string[], code: string): string[] {
  return list.filter((x) => !same(x, code));
}

/** The cause text from a link's # part, or null when it isn't a plain short name. */
export function causeLinkText(hash: string): string | null {
  let t = hash.replace(/^#/, "");
  try { t = decodeURIComponent(t); } catch { return null; }
  return /^[A-Za-z0-9][A-Za-z0-9_-]{1,63}$/.test(t) ? t : null;
}

const slug = (s: string) => s.toLowerCase().replace(/[^a-z0-9]/g, "");

/** The one cause a link names: its code, or its name with spaces and punctuation dropped. Two matches = none. */
export function matchCauseFromLink(text: string, list: Charity[]): Charity | null {
  const byCode = list.filter((c) => same(c.code, text));
  if (byCode.length === 1) return byCode[0]!;
  const t = slug(text);
  if (t.length < 2) return null;
  const byName = list.filter((c) => slug(c.name) === t || slug(c.code) === t);
  return byName.length === 1 ? byName[0]! : null;
}

export function readFavorites(): string[] {
  try { return normalizeFavorites(JSON.parse(localStorage.getItem(FAVORITES_KEY) ?? "[]")); } catch { return []; }
}

export function writeFavorites(list: string[]) {
  try { localStorage.setItem(FAVORITES_KEY, JSON.stringify(normalizeFavorites(list))); } catch { /* storage unavailable */ }
}

/** Move a cause link out of the address bar into this tab's memory. True when one was found. */
export function captureGiveLink(): boolean {
  if (typeof window === "undefined") return false;
  const t = causeLinkText(window.location.hash);
  if (!t || document.getElementById(t)) return false;
  try { sessionStorage.setItem(PENDING_LINK_KEY, t); } catch { return false; }
  window.history.replaceState(window.history.state, "", window.location.pathname + window.location.search);
  return true;
}

/** Hosts whose printed or shared cause codes the camera accepts. */
const CAUSE_CODE_HOSTS = new Set(["cannabiscoins.com"]);
export const GIVE_LINK_EVENT = "nectargive:give-link";

/** The cause name in a scanned cause code (this wallet's own https link with a #name), else null. */
export function causeTextFromScan(raw: string): string | null {
  try {
    const u = new URL(raw);
    if (u.protocol !== "https:" || u.username || u.password || u.port || u.search) return null;
    if (!CAUSE_CODE_HOSTS.has(u.hostname.toLowerCase()) || !["/", "/wallet", "/give"].includes(u.pathname)) return null;
    return causeLinkText(u.hash);
  } catch { return null; }
}

/** Remember a cause offered by a scanned code; the wallet home asks before anything changes. */
export function offerCause(text: string): boolean {
  const t = causeLinkText(text);
  if (!t) return false;
  try { sessionStorage.setItem(PENDING_LINK_KEY, t); } catch { return false; }
  window.dispatchEvent(new Event(GIVE_LINK_EVENT));
  return true;
}

/**
 * The "who do you want to support?" popup is switched off.
 * Bobby, Dec 18 2026: "we're not using that feature just yet."
 * Flip this to true to bring the popup back; nothing else about Give changes.
 */
export const GIVE_CAUSE_PROMPT_ENABLED = false;

/** The rules behind the popup: ask only once we know the wallet has no saved cause and there is a verified list to pick from. */
export function causePromptRules(s: { unlocked: boolean; savedKnown: boolean; chosen: string | null; listReady: boolean; skipped: boolean }): boolean {
  return s.unlocked && s.savedKnown && !s.chosen && s.listReady && !s.skipped;
}

/** Whether the popup should open right now: the rules, and only while the feature is switched on. */
export function shouldAskForCause(s: { unlocked: boolean; savedKnown: boolean; chosen: string | null; listReady: boolean; skipped: boolean }): boolean {
  return GIVE_CAUSE_PROMPT_ENABLED && causePromptRules(s);
}

export function readPendingLink(): string | null {
  try { const t = sessionStorage.getItem(PENDING_LINK_KEY); return t ? causeLinkText(t) : null; } catch { return null; }
}

export function clearPendingLink() {
  try { sessionStorage.removeItem(PENDING_LINK_KEY); } catch { /* nothing to clear */ }
}
