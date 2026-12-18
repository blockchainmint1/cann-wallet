import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { changeVaultPassword, createMnemonic, createVault, deleteVault, hasVault, recoverVaultFromMirror, unlockVault } from "./vault";
import { setVaultMirror, type VaultMirror } from "./vault-mirror";

const SLOT = "cryptopop.wallet.vault.v1";

function memoryStorage() {
  const m = new Map<string, string>();
  return {
    getItem: (k: string) => m.get(k) ?? null,
    setItem: (k: string, v: string) => void m.set(k, v),
    removeItem: (k: string) => void m.delete(k),
    clear: () => m.clear(),
  };
}

function memoryMirror(): VaultMirror & { value: string | null; failPut: boolean; failRemove: number } {
  const self = {
    value: null as string | null,
    get: async () => self.value,
    failPut: false,
    failRemove: 0,
    put: async (v: string) => { if (self.failPut) return false; self.value = v; return true; },
    remove: async () => { if (self.failRemove > 0) { self.failRemove--; return false; } self.value = null; return true; },
  };
  return self;
}

describe("the wallet survives the phone emptying one store", () => {
  let storage: ReturnType<typeof memoryStorage>;
  let mirror: ReturnType<typeof memoryMirror>;
  beforeEach(() => {
    storage = memoryStorage();
    mirror = memoryMirror();
    vi.stubGlobal("window", {});
    vi.stubGlobal("localStorage", storage);
    vi.stubGlobal("sessionStorage", memoryStorage());
    setVaultMirror(mirror);
  });
  afterEach(() => {
    setVaultMirror(null);
    vi.unstubAllGlobals();
  });

  it("puts the same wallet back, still locked by its password", async () => {
    const words = createMnemonic();
    await createVault(words, "password-one", "generated");
    storage.clear();
    expect(hasVault()).toBe(false);
    expect(await recoverVaultFromMirror()).toBe(true);
    expect(await unlockVault("wrong-password")).toBeNull();
    expect((await unlockVault("password-one"))?.mnemonic).toBe(words);
  });

  it("never brings back a wallet the owner removed", async () => {
    await createVault(createMnemonic(), "password-one", "generated");
    expect(await deleteVault()).toBe(true);
    mirror.value = JSON.stringify({ blob: { ct: "stale" }, meta: {} });
    expect(await recoverVaultFromMirror()).toBe(false);
    expect(hasVault()).toBe(false);
    expect(mirror.value).toBeNull();
  });

  it("never replaces a saved wallet, even a damaged one, with the second copy", async () => {
    await createVault(createMnemonic(), "password-one", "generated");
    storage.setItem(SLOT, "{not json");
    expect(await recoverVaultFromMirror()).toBe(false);
    expect(storage.getItem(SLOT)).toBe("{not json");
  });

  it("keeps only the new password's copy after a password change", async () => {
    const words = createMnemonic();
    await createVault(words, "password-one", "generated");
    await changeVaultPassword("password-one", "password-two");
    storage.clear();
    expect(await recoverVaultFromMirror()).toBe(true);
    expect(await unlockVault("password-one")).toBeNull();
    expect((await unlockVault("password-two"))?.mnemonic).toBe(words);
  });

  it("reports removal as unconfirmed until the second copy is really gone", async () => {
    await createVault(createMnemonic(), "password-one", "generated");
    mirror.failRemove = 5;
    expect(await deleteVault()).toBe(false);
    expect(hasVault()).toBe(false);
    expect(mirror.value).not.toBeNull();
    // The next open finishes the job and never restores it.
    mirror.failRemove = 0;
    expect(await recoverVaultFromMirror()).toBe(false);
    expect(mirror.value).toBeNull();
    expect(hasVault()).toBe(false);
  });

  it("confirms removal when the second copy goes on the second try", async () => {
    await createVault(createMnemonic(), "password-one", "generated");
    mirror.failRemove = 1;
    expect(await deleteVault()).toBe(true);
    expect(mirror.value).toBeNull();
  });

  it("drops the second copy rather than keep the old password's when it can't be updated", async () => {
    const words = createMnemonic();
    await createVault(words, "password-one", "generated");
    mirror.failPut = true;
    await changeVaultPassword("password-one", "password-two");
    expect(mirror.value).toBeNull();
    storage.clear();
    expect(await recoverVaultFromMirror()).toBe(false);
    expect(await unlockVault("password-one")).toBeNull();
  });

  it("copies a wallet made before the second copy existed", async () => {
    await createVault(createMnemonic(), "password-one", "generated");
    const saved = storage.getItem(SLOT);
    mirror.value = null;
    expect(await recoverVaultFromMirror()).toBe(false);
    expect(mirror.value).toBe(saved);
  });

  it("offers setup when neither store holds a wallet", async () => {
    expect(await recoverVaultFromMirror()).toBe(false);
    expect(hasVault()).toBe(false);
  });
});
