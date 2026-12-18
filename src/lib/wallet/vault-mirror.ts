/**
 * Second on-device copy of the password-encrypted wallet, kept in the browser's
 * database (IndexedDB) beside the localStorage copy. Same site, same phone,
 * same ciphertext: nothing is sent anywhere and no key or password is stored.
 * If one store is emptied by the phone, the wallet is put back from the other.
 * Every call is best effort and never throws.
 */
export interface VaultMirror {
  get(): Promise<string | null>;
  /** True only when the phone confirmed the copy was saved. */
  put(value: string): Promise<boolean>;
  /** True only when the phone confirmed the copy is gone. */
  remove(): Promise<boolean>;
}

const DB_NAME = "cannabiscoins.wallet";
const STORE = "vault";
const RECORD = "v1";
/** A slow or blocked database must never hold up the wallet screen. */
const TIMEOUT_MS = 1500;

function openDb(): Promise<IDBDatabase | null> {
  return new Promise((resolve) => {
    try {
      if (typeof indexedDB === "undefined") return resolve(null);
      const req = indexedDB.open(DB_NAME, 1);
      req.onupgradeneeded = () => {
        if (!req.result.objectStoreNames.contains(STORE)) req.result.createObjectStore(STORE);
      };
      req.onsuccess = () => resolve(req.result);
      req.onerror = () => resolve(null);
      req.onblocked = () => resolve(null);
    } catch {
      resolve(null);
    }
  });
}

function run<T>(mode: IDBTransactionMode, work: (s: IDBObjectStore) => IDBRequest, fallback: T, done: T = fallback): Promise<T> {
  const job = (async () => {
    const db = await openDb();
    if (!db) return fallback;
    try {
      return await new Promise<T>((resolve) => {
        const tx = db.transaction(STORE, mode);
        const req = work(tx.objectStore(STORE));
        let value = done;
        req.onsuccess = () => { if (mode === "readonly") value = req.result as T; };
        tx.oncomplete = () => resolve(value);
        tx.onerror = () => resolve(fallback);
        tx.onabort = () => resolve(fallback);
      });
    } catch {
      return fallback;
    } finally {
      db.close();
    }
  })();
  return Promise.race([job, new Promise<T>((resolve) => setTimeout(() => resolve(fallback), TIMEOUT_MS))]);
}

const browserMirror: VaultMirror = {
  async get() {
    const v = await run<unknown>("readonly", (s) => s.get(RECORD), null);
    return typeof v === "string" ? v : null;
  },
  put: (value) => run<boolean>("readwrite", (s) => s.put(value, RECORD), false, true),
  remove: () => run<boolean>("readwrite", (s) => s.delete(RECORD), false, true),
};

let mirror: VaultMirror = browserMirror;

/** Tests swap in a memory copy. */
export function setVaultMirror(next: VaultMirror | null): void {
  mirror = next ?? browserMirror;
}

export function vaultMirror(): VaultMirror {
  return mirror;
}
