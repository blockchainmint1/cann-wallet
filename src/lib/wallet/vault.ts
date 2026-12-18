/**
 * Non-custodial CannabisCoins Wallet vault.
 *
 * A single BIP39 mnemonic is encrypted with the user's device password
 * (PBKDF2-SHA256 → AES-GCM) and stored in localStorage. The plaintext
 * mnemonic only ever lives in memory. Reloading requires another unlock.
 */
import { generateMnemonic, validateMnemonic } from "@scure/bip39";
import { wordlist } from "@scure/bip39/wordlists/english.js";
import { encryptJson, decryptJson, type EncryptedBlob } from "./crypto";
import { vaultMirror } from "./vault-mirror";

const VAULT_KEY = "cryptopop.wallet.vault.v1";
const SESSION_KEY = "cryptopop.wallet.session.v1";
const BACKUP_KEY = "cryptopop.wallet.backed-up.v1";
/** Legacy custodial-era mnemonic key — migrated in on first load. */
const LEGACY_MNEMONIC_KEY = "cryptopop:mnemonic";
/** Face ID / fingerprint copy of the vault (see passkey-unlock.ts). */
export const PASSKEY_KEY = "cryptopop.wallet.passkey.v1";
/** Set when the owner removes the wallet, so the second copy can never bring it back. */
const REMOVED_KEY = "cryptopop.wallet.removed.v1";

function isStoredVault(raw: string): boolean {
  try {
    return typeof (JSON.parse(raw) as StoredVault)?.blob?.ct === "string";
  } catch {
    return false;
  }
}

/** Save the encrypted wallet in both on-device stores. */
async function writeVault(stored: StoredVault): Promise<void> {
  const raw = JSON.stringify(stored);
  localStorage.setItem(VAULT_KEY, raw);
  localStorage.removeItem(REMOVED_KEY);
  // If the second copy can't be updated, drop it: an older copy (old password) must never come back.
  if (!(await mirrorTwice((m) => m.put(raw)))) await mirrorTwice((m) => m.remove());
}

/** Two tries at a second-copy change; true only when the phone confirmed it. Never throws. */
async function mirrorTwice(change: (m: ReturnType<typeof vaultMirror>) => Promise<boolean>): Promise<boolean> {
  for (let i = 0; i < 2; i++) {
    try { if (await change(vaultMirror())) return true; } catch { /* try again */ }
  }
  return false;
}

/**
 * Run once before deciding "wallet or no wallet". If the phone emptied the
 * main store but the second copy survived, put the same encrypted wallet back
 * (it still needs the password). Never overwrites anything already saved, and
 * never brings back a wallet the owner removed. True when a wallet was restored.
 */
export async function recoverVaultFromMirror(): Promise<boolean> {
  if (typeof window === "undefined") return false;
  try {
    const m = vaultMirror();
    if (localStorage.getItem(REMOVED_KEY) !== null) {
      await m.remove();
      return false;
    }
    const current = localStorage.getItem(VAULT_KEY);
    if (current !== null) {
      // Keep the second copy equal to the saved wallet (also covers wallets made before it existed).
      if (isStoredVault(current) && (await m.get()) !== current) await m.put(current);
      return false;
    }
    const copy = await m.get();
    if (!copy || !isStoredVault(copy)) return false;
    // Re-check: nothing may have been saved while we were reading.
    if (localStorage.getItem(VAULT_KEY) !== null || localStorage.getItem(REMOVED_KEY) !== null) return false;
    localStorage.setItem(VAULT_KEY, copy);
    return true;
  } catch {
    return false;
  }
}

/** Best effort: tell the phone's password manager to hide a passkey we no longer use. */
export function signalForgottenPasskey(rpId: string, credentialId: string): void {
  try {
    const pkc = (globalThis as { PublicKeyCredential?: unknown }).PublicKeyCredential as
      | { signalUnknownCredential?: (o: { rpId: string; credentialId: string }) => Promise<void> }
      | undefined;
    void pkc?.signalUnknownCredential?.({ rpId, credentialId })?.catch(() => undefined);
  } catch {
    /* unsupported */
  }
}

/**
 * Any vault rewrite (new wallet, password change) or removal invalidates the
 * passkey copy, and the phone's password manager is told to drop the passkey.
 */
export function clearPasskeyRecord(): void {
  try {
    const raw = localStorage.getItem(PASSKEY_KEY);
    localStorage.removeItem(PASSKEY_KEY);
    if (raw) {
      const r = JSON.parse(raw) as { rpId?: unknown; credId?: unknown };
      if (typeof r?.rpId === "string" && typeof r?.credId === "string") signalForgottenPasskey(r.rpId, r.credId);
    }
  } catch {
    /* ignore */
  }
}

/** Idle time before the wallet auto-locks. */
export const AUTO_LOCK_MS = 10 * 60 * 1000;

export type VaultOrigin = "coin" | "generated" | "imported";

export interface VaultMeta {
  origin: VaultOrigin;
  createdAt: number;
}

export interface VaultPayload extends VaultMeta {
  mnemonic: string;
  /**
   * "passkey" = every payment / sensitive change needs a fresh Face ID /
   * fingerprint check (or the password). Lives inside the password-encrypted
   * payload, so deleting the passkey copy can't switch the check off.
   */
  approval?: "passkey";
}

interface StoredVault {
  blob: EncryptedBlob;
  meta: VaultMeta;
}

export function loadVault(): StoredVault | null {
  if (typeof window === "undefined") return null;
  const raw = localStorage.getItem(VAULT_KEY);
  if (!raw) return null;
  try {
    const parsed = JSON.parse(raw) as StoredVault;
    return parsed?.blob?.ct ? parsed : null;
  } catch {
    return null;
  }
}

/**
 * True when anything is saved in the wallet slot, readable or not. A damaged
 * entry still counts: the phone must never offer fresh setup over it.
 */
export function hasVault(): boolean {
  if (typeof window === "undefined") return false;
  return localStorage.getItem(VAULT_KEY) !== null;
}

export function vaultMeta(): VaultMeta | null {
  return loadVault()?.meta ?? null;
}

/**
 * Remove the wallet from this phone. The main copy and unlock records go at
 * once; the result is true only when the second copy is confirmed gone too.
 * When false, the removal marker stops it returning and the next open deletes it.
 */
export async function deleteVault(): Promise<boolean> {
  if (typeof window === "undefined") return false;
  localStorage.removeItem(VAULT_KEY);
  try { localStorage.setItem(REMOVED_KEY, new Date().toISOString()); } catch { /* storage unavailable */ }
  localStorage.removeItem(BACKUP_KEY);
  localStorage.removeItem(LEGACY_MNEMONIC_KEY);
  clearPasskeyRecord();
  clearSession();
  return mirrorTwice((m) => m.remove());
}

/** True when a pre-vault plaintext mnemonic is still sitting in localStorage. */
export function legacyMnemonic(): string | null {
  if (typeof window === "undefined") return null;
  const m = localStorage.getItem(LEGACY_MNEMONIC_KEY);
  return m && isValidMnemonic(m) ? m : null;
}

/**
 * Generate a BIP39 phrase from the platform CSPRNG.
 *
 * Entropy chain: crypto.getRandomValues (OS CSPRNG — /dev/urandom, SecRandom,
 * BCryptGenRandom) → @noble/hashes randomBytes → @scure/bip39. No Math.random,
 * no user-supplied or time-based seeding anywhere. 128 bits = 12 words,
 * 256 bits = 24 words.
 */
export function createMnemonic(strength: 128 | 256 = 128): string {
  // Fail loudly rather than fall back to a weak RNG in a degraded webview.
  const c = typeof globalThis !== "undefined" ? globalThis.crypto : undefined;
  if (!c || typeof c.getRandomValues !== "function") {
    throw new Error(
      "This device has no secure random number generator, so a wallet can't be created here safely.",
    );
  }
  // Sanity check: a CSPRNG must not hand back an all-zero buffer.
  const probe = c.getRandomValues(new Uint8Array(32));
  if (probe.every((b) => b === 0)) {
    throw new Error("Secure random number generator failed a self-check. Wallet not created.");
  }
  const m = generateMnemonic(wordlist, strength);
  // Never emit a phrase that fails its own checksum.
  if (!validateMnemonic(m, wordlist)) throw new Error("Generated phrase failed validation.");
  return m;
}


export function normalizeMnemonic(m: string): string {
  return m.trim().toLowerCase().replace(/\s+/g, " ");
}

export function isValidMnemonic(m: string): boolean {
  return validateMnemonic(normalizeMnemonic(m), wordlist);
}

export async function createVault(
  mnemonic: string,
  password: string,
  origin: VaultOrigin,
  opts: { approval?: "passkey"; replace?: boolean } = {},
): Promise<VaultPayload> {
  // Setup and restore may only fill an empty slot; removing a wallet is its own confirmed step.
  if (!opts.replace && hasVault()) {
    throw new Error("A wallet is already saved on this phone. Unlock it, or remove it first.");
  }
  const normalized = normalizeMnemonic(mnemonic);
  if (!isValidMnemonic(normalized)) throw new Error("That recovery phrase isn't valid.");
  if (password.length < 8) throw new Error("Password must be at least 8 characters.");
  const payload: VaultPayload = { mnemonic: normalized, origin, createdAt: Date.now() };
  if (opts.approval === "passkey") payload.approval = "passkey";
  const blob = await encryptJson(payload, password);
  clearPasskeyRecord();
  await writeVault({ blob, meta: { origin, createdAt: payload.createdAt } });
  localStorage.removeItem(LEGACY_MNEMONIC_KEY);
  // A coin-backed wallet is backed up by definition — the coin IS the backup.
  if (origin === "coin") markBackedUp();
  cacheSession(payload);
  return payload;
}

export async function unlockVault(password: string): Promise<VaultPayload | null> {
  const stored = loadVault();
  if (!stored) return null;
  try {
    const payload = await decryptJson<VaultPayload>(stored.blob, password);
    cacheSession(payload);
    return payload;
  } catch {
    return null;
  }
}

/** Check the password without touching the unlocked session. */
export async function checkVaultPassword(password: string): Promise<VaultPayload | null> {
  const stored = loadVault();
  if (!stored || !password) return null;
  try {
    return await decryptJson<VaultPayload>(stored.blob, password);
  } catch {
    return null;
  }
}

/**
 * Turn the "approval required" flag on or off inside the password vault.
 * Needs the password. Leaves the passkey copy alone (the caller writes or
 * clears it right after). Returns the new payload and vault ciphertext.
 */
export async function setVaultApproval(
  password: string,
  approval: "passkey" | null,
): Promise<{ payload: VaultPayload; ct: string }> {
  const stored = loadVault();
  if (!stored) throw new Error("No wallet on this phone.");
  const current = await checkVaultPassword(password);
  if (!current || !isValidMnemonic(current.mnemonic)) throw new Error("Wrong password");
  const payload: VaultPayload = { mnemonic: normalizeMnemonic(current.mnemonic), origin: current.origin, createdAt: current.createdAt };
  if (approval) payload.approval = approval;
  const blob = await encryptJson(payload, password);
  await writeVault({ blob, meta: stored.meta });
  cacheSession(payload);
  return { payload, ct: blob.ct };
}

/**
 * Re-encrypt the vault under a new password. The Face ID copy is dropped (it
 * belongs to the old vault), but the "approval required" flag is carried over,
 * so payments ask for the password until Face ID is set up again — a password
 * change must never switch the payment check off. Returns true when that
 * happened, so the screen can tell the person.
 */
export async function changeVaultPassword(current: string, next: string): Promise<{ faceIdNeedsSetup: boolean }> {
  const payload = await unlockVault(current);
  if (!payload) throw new Error("Current password is wrong.");
  const keep = payload.approval === "passkey";
  await createVault(payload.mnemonic, next, payload.origin, keep ? { approval: "passkey", replace: true } : { replace: true });
  return { faceIdNeedsSetup: keep };
}

export const WALLET_REMOVED_NOTE = "Wallet removed from this device";
export const WALLET_REMOVED_PENDING_NOTE =
  "Wallet removed. This phone hasn't confirmed its spare locked copy is cleared yet — open CannabisCoins once more to finish.";

/** Fired when a payment check finds the wallet already auto-locked. */
export const WALLET_LOCKED_EVENT = "cryptopop:wallet-locked";

export const PASSWORD_CHANGED_FACE_ID_NOTE =
  "Password changed. Face ID / fingerprint was turned off — payments will ask for your password until you turn it on again in Settings.";

/* ------------------------------ session cache ----------------------------- */

interface SessionEntry extends VaultPayload {
  touchedAt: number;
}
let memorySession: SessionEntry | null = null;

export function cacheSession(payload: VaultPayload): void {
  memorySession = { ...payload, touchedAt: Date.now() };
  try { sessionStorage.removeItem(SESSION_KEY); } catch { /* cleanup old versions */ }
}

export function loadSession(): VaultPayload | null {
  if (typeof window === "undefined") return null;
  try {
    sessionStorage.removeItem(SESSION_KEY);
    const entry = memorySession;
    if (!entry?.mnemonic || Date.now() - entry.touchedAt > AUTO_LOCK_MS) {
      clearSession();
      return null;
    }
    return {
      mnemonic: entry.mnemonic,
      origin: entry.origin,
      createdAt: entry.createdAt,
      ...(entry.approval ? { approval: entry.approval } : {}),
    };
  } catch {
    return null;
  }
}

export function touchSession(): void {
  if (memorySession) memorySession.touchedAt = Date.now();
}

export function clearSession(): void {
  memorySession = null;
  try {
    sessionStorage.removeItem(SESSION_KEY);
  } catch {
    /* ignore */
  }
}

/* -------------------------------- backups -------------------------------- */

export function markBackedUp(): void {
  try {
    localStorage.setItem(BACKUP_KEY, new Date().toISOString());
  } catch {
    /* ignore */
  }
}

export function isBackedUp(): boolean {
  if (typeof window === "undefined") return false;
  return localStorage.getItem(BACKUP_KEY) !== null;
}
