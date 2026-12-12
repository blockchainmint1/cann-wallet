import { describe, expect, it } from "vitest";
import { activityRow, decodeOmni, omniReference, type MempoolTx } from "./wallet-activity-decode";

const MAIN = "TmainMainMainMainMainMainMainMain01";
const LEGACY = "TlegacyLegacyLegacyLegacyLegacy0002";
const SENDER = "TsenderSenderSenderSenderSender0003";
const OTHER = "TotherOtherOtherOtherOtherOther0004";

/** OP_RETURN "omni" + version 0 + type + property 39 + amount in 1e-8 units. */
const payload = (type: number, units: bigint) =>
  "6a14" + "6f6d6e69" + "0000" + type.toString(16).padStart(4, "0") + "00000027" +
  units.toString(16).padStart(16, "0") + (type === 55 ? "00" : "");
const TEN = 1_000_000_000n;

const tx = (type: number, outputs: string[], sender = SENDER): MempoolTx => ({
  txid: "2d0aba0bf1" + "0".repeat(54),
  status: { confirmed: true, block_time: 100 },
  vin: [{ prevout: { scriptpubkey_address: sender, value: 10_000 } }],
  vout: [
    { scriptpubkey: payload(type, TEN), value: 0 },
    ...outputs.map((a) => ({ scriptpubkey_address: a, scriptpubkey: "76a9", value: 546 })),
  ],
});
const row = (t: MempoolTx, addr: string) => activityRow(t, addr, decodeOmni(t), true);

describe("which address a TSD payment credits in history", () => {
  for (const type of [0, 55]) {
    it(`type ${type}: credits only the last non-sender output, not a dust output to the wallet's other address`, () => {
      const t = tx(type, [LEGACY, SENDER, MAIN]);
      expect(decodeOmni(t)?.references).toEqual([MAIN]);
      expect(row(t, MAIN).token).toEqual({ symbol: "TSD", propertyId: 39, amount: 10 });
      expect(row(t, MAIN).direction).toBe("in");
      expect(row(t, LEGACY).token).toBeNull();
    });
  }
  it("credits the legacy address when it is the last output, and not the main one", () => {
    const t = tx(0, [MAIN, LEGACY]);
    expect(row(t, LEGACY).token?.amount).toBe(10);
    expect(row(t, MAIN).token).toBeNull();
  });
  it("ignores the sender's change wherever it sits", () => {
    expect(omniReference(tx(0, [SENDER, MAIN]), SENDER)).toBe(MAIN);
    expect(omniReference(tx(0, [MAIN, SENDER]), SENDER)).toBe(MAIN);
    expect(omniReference(tx(0, [SENDER]), SENDER)).toBeNull();
  });
  it("shows the sender a send of the full amount to the credited address", () => {
    const t = tx(0, [OTHER, MAIN], MAIN);
    const sent = row(t, MAIN);
    expect(sent.direction).toBe("out");
    expect(sent.token?.amount).toBe(10);
    expect(sent.counterparty).toBe(OTHER);
    expect(row(t, OTHER).token?.amount).toBe(10);
  });
  it("credits no token to an address that only appears as a bystander output", () => {
    const bystander = row(tx(55, [OTHER, MAIN]), OTHER);
    expect(bystander.token).toBeNull();
    expect(bystander.account).toBe(OTHER);
  });
  it("still gives each Send-To-Many recipient only its own share", () => {
    const stm: MempoolTx = {
      txid: "a".repeat(64),
      vin: [{ prevout: { scriptpubkey_address: SENDER, value: 10_000 } }],
      vout: [
        { scriptpubkey: "6a" + "00" + "6f6d6e69" + "0000" + "0007" + "00000027" + "02" +
            "01" + (900_000_000n).toString(16).padStart(16, "0") +
            "02" + (100_000_000n).toString(16).padStart(16, "0"), value: 0 },
        { scriptpubkey_address: MAIN, value: 546 },
        { scriptpubkey_address: LEGACY, value: 546 },
      ],
    };
    expect(row(stm, MAIN).token?.amount).toBe(9);
    expect(row(stm, LEGACY).token?.amount).toBe(1);
    expect(row(stm, SENDER).token?.amount).toBe(10);
  });
});
