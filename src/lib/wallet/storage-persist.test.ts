import { describe, expect, it, vi } from "vitest";
import { requestDurableStorage } from "./storage-persist";

describe("requestDurableStorage", () => {
  it("asks the browser to keep the wallet when it is not already kept", async () => {
    const persist = vi.fn(async () => true);
    expect(await requestDurableStorage({ persist, persisted: async () => false })).toBe(true);
    expect(persist).toHaveBeenCalledOnce();
  });
  it("does not ask again once the browser already keeps it", async () => {
    const persist = vi.fn(async () => true);
    expect(await requestDurableStorage({ persist, persisted: async () => true })).toBe(true);
    expect(persist).not.toHaveBeenCalled();
  });
  it("never fails wallet setup when the browser refuses or lacks the feature", async () => {
    expect(await requestDurableStorage(undefined)).toBe(false);
    expect(await requestDurableStorage({})).toBe(false);
    expect(await requestDurableStorage({ persist: async () => { throw new Error("blocked"); } })).toBe(false);
  });
});
