import { describe, expect, it, vi } from "vitest";
import { cardRoutingUrl, programCardRouting } from "./nfc-routing";

const ID = "11111111-2222-4333-8444-555555555555";
const URL = "https://cannabiscoins.com/nfc/11111111-2222-4333-8444-555555555555";

function fakeReaders(uid = "04:A1:B2:C3", verifiedUrl = URL, secondUid = uid) {
  let scans = 0;
  const write = vi.fn(async () => undefined);
  class FakeReader {
    onreading: ((event: { serialNumber?: string; message: { records: Array<{ recordType: string; data: DataView }> } }) => void) | null = null;
    onreadingerror: (() => void) | null = null;
    write = write;
    async scan() {
      const first = scans++ === 0;
      queueMicrotask(() => {
        const data = new TextEncoder().encode(verifiedUrl);
        this.onreading?.({ serialNumber: first ? uid : secondUid, message: { records: [{ recordType: "url", data: new DataView(data.buffer) }] } });
      });
    }
  }
  return { FakeReader, write };
}

describe("CannabisCoins card routing", () => {
  it("writes only the canonical receiving URL, never a preview or source-wallet host", () => {
    expect(cardRoutingUrl(ID)).toBe(URL);
    expect(() => cardRoutingUrl("https://other.example")).toThrow();
  });
  it("checks the full normalized UID before writing and verifies URL read-back", async () => {
    const { FakeReader, write } = fakeReaders();
    const confirm = vi.fn(async () => true);
    await programCardRouting(ID, confirm, vi.fn(), FakeReader);
    expect(confirm).toHaveBeenCalledWith("04A1B2C3");
    expect(write).toHaveBeenCalledWith({ records: [{ recordType: "url", data: URL }] }, expect.objectContaining({ overwrite: true }));
  });
  it("never writes when the signed owner/card UID check fails", async () => {
    const { FakeReader, write } = fakeReaders();
    await expect(programCardRouting(ID, async () => false, vi.fn(), FakeReader)).rejects.toThrow("not the linked card");
    expect(write).not.toHaveBeenCalled();
  });
  it("never writes a card with no readable UID", async () => {
    const { FakeReader, write } = fakeReaders("");
    await expect(programCardRouting(ID, async () => true, vi.fn(), FakeReader)).rejects.toThrow("not the linked card");
    expect(write).not.toHaveBeenCalled();
  });
  it("rejects a read-back URL for a different wallet", async () => {
    const { FakeReader } = fakeReaders("04A1B2C3", "https://cryptopop.org");
    await expect(programCardRouting(ID, async () => true, vi.fn(), FakeReader)).rejects.toThrow("wasn't verified");
  });
  it("rejects a different card on verification", async () => {
    const { FakeReader } = fakeReaders("04A1B2C3", URL, "04DEAD00");
    await expect(programCardRouting(ID, async () => true, vi.fn(), FakeReader)).rejects.toThrow("wasn't verified");
  });
});