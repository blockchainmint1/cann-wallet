import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { changeVaultPassword, createMnemonic, createVault, hasVault, unlockVault } from "./vault";

function memoryStorage() {
  const m = new Map<string, string>();
  return {
    getItem: (k: string) => m.get(k) ?? null,
    setItem: (k: string, v: string) => void m.set(k, v),
    removeItem: (k: string) => void m.delete(k),
  };
}

describe("a saved wallet is never replaced by setup", () => {
  beforeEach(() => {
    vi.stubGlobal("window", {});
    vi.stubGlobal("localStorage", memoryStorage());
  });
  afterEach(() => vi.unstubAllGlobals());

  it("refuses to set up a second wallet over the saved one, which still unlocks", async () => {
    const first = createMnemonic();
    await createVault(first, "password-one", "generated");
    await expect(createVault(createMnemonic(), "password-two", "generated")).rejects.toThrow(/already saved/);
    expect((await unlockVault("password-one"))?.mnemonic).toBe(first);
  });

  it("treats a damaged saved wallet as present, not as an empty phone", async () => {
    localStorage.setItem("cryptopop.wallet.vault.v1", "{not json");
    expect(hasVault()).toBe(true);
    await expect(createVault(createMnemonic(), "password-two", "generated")).rejects.toThrow(/already saved/);
    expect(localStorage.getItem("cryptopop.wallet.vault.v1")).toBe("{not json");
  });

  it("still lets the owner change the password of the same wallet", async () => {
    const first = createMnemonic();
    await createVault(first, "password-one", "generated");
    await changeVaultPassword("password-one", "password-two");
    expect((await unlockVault("password-two"))?.mnemonic).toBe(first);
  });
});
