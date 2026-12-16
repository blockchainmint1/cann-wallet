import { describe, expect, it } from "vitest";
import { activityRow, decodeOmni, type MempoolTx } from "./wallet-activity-decode";
import { pendingIncomingTsd } from "./wallet-activity-merge";
import { balanceUnits, verifyActivityTokens, type TokenReaders } from "./wallet-activity-verify";

const ME = "TmeMeMeMeMeMeMeMeMeMeMeMeMeMeMeMe1";
const SENDER = "TsenderSenderSenderSenderSender002";

/** A transaction whose note claims `tsd` TSD from SENDER to ME. Anyone can broadcast one. */
function claim(tsd: number, confirmed: boolean, txid = "ab".repeat(32)): MempoolTx {
  const units = BigInt(Math.round(tsd * 1e8)).toString(16).padStart(16, "0");
  return {
    txid,
    status: confirmed ? { confirmed: true, block_time: 1_800_000_000 } : { confirmed: false },
    vin: [{ prevout: { scriptpubkey_address: SENDER, value: 50_000 } }],
    vout: [
      { scriptpubkey: "6a14" + "6f6d6e69" + "00000000" + "00000027" + units, value: 0 },
      { scriptpubkey_address: ME, value: 546 },
    ],
  };
}

const rows = (...txs: MempoolTx[]) =>
  txs.map((tx) => { const omni = decodeOmni(tx); return { row: activityRow(tx, ME, omni, true), omni }; });

const readers = (over: Partial<TokenReaders> = {}): TokenReaders => ({
  confirmedValid: async () => null,
  senderUnits: async () => null,
  ...over,
});

describe("token amounts are shown only when the token network backs them", () => {
  it("shows no banner amount for a waiting transfer from a sender without the funds", async () => {
    const items = rows(claim(1_000_000, false));
    expect(pendingIncomingTsd(items.map((i) => i.row))).toBe(1_000_000); // what the note alone claims
    const shown = await verifyActivityTokens(items, readers({ senderUnits: async () => 0n }));
    expect(shown[0]?.token).toBeNull();
    expect(pendingIncomingTsd(shown)).toBe(0);
  });
  it("shows no amount when the sender's funds cannot be read", async () => {
    const shown = await verifyActivityTokens(rows(claim(25, false)), readers());
    expect(pendingIncomingTsd(shown)).toBe(0);
    const failing = readers({ senderUnits: async () => { throw new Error("down"); } });
    expect(pendingIncomingTsd(await verifyActivityTokens(rows(claim(25, false)), failing))).toBe(0);
  });
  it("counts a waiting transfer when the sender holds enough TSD", async () => {
    const shown = await verifyActivityTokens(rows(claim(25, false)), readers({ senderUnits: async () => 2_500_000_000n }));
    expect(pendingIncomingTsd(shown)).toBe(25);
  });
  it("does not count the same sender's funds twice across two waiting transfers", async () => {
    const items = rows(claim(25, false, "01".repeat(32)), claim(25, false, "02".repeat(32)));
    const shown = await verifyActivityTokens(items, readers({ senderUnits: async () => 2_500_000_000n }));
    expect(pendingIncomingTsd(shown)).toBe(25);
  });
  it("shows a confirmed amount only when the token network reports the transfer valid", async () => {
    const items = rows(claim(19.64, true));
    const valid = await verifyActivityTokens(items, readers({ confirmedValid: async () => true }));
    expect(valid[0]?.token?.amount).toBe(19.64);
    const invalid = await verifyActivityTokens(items, readers({ confirmedValid: async () => false }));
    expect(invalid[0]?.token).toBeNull();
    const unknown = await verifyActivityTokens(items, readers());
    expect(unknown[0]?.token).toBeNull();
  });
  it("reads the node's balance text exactly", () => {
    expect(balanceUnits("19.64000000", true)).toBe(1_964_000_000n);
    expect(balanceUnits("12", false)).toBe(12n);
    expect(balanceUnits("1e9", true)).toBeNull();
    expect(balanceUnits(undefined, true)).toBeNull();
  });
});
