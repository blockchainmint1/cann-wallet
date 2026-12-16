import { describe, expect, it } from "vitest";
import type { WalletTx } from "./wallet-activity.functions";
import { mergeWalletActivity, pendingIncomingTsd } from "./wallet-activity-merge";

const received: WalletTx = {
  txid: "2d0aba0bf1" + "0".repeat(54), time: 100, confirmed: true,
  direction: "in", txc: 0.00000546,
  token: { symbol: "TSD", propertyId: 39, amount: 10 },
};

describe("combined wallet activity", () => {
  it("shows the repeated +10 TSD transaction once, without adding its amounts", () => {
    expect(mergeWalletActivity([[received], [{ ...received }]])).toEqual([received]);
  });
  it("removes repeated transactions within a single explorer reply too", () => {
    expect(mergeWalletActivity([[received, received]])).toEqual([received]);
  });
  it("keeps different full IDs even if their displayed prefixes and amounts match", () => {
    const another = { ...received, txid: "2d0aba0bf1" + "1".repeat(54) };
    expect(mergeWalletActivity([[received], [another]])).toEqual([received, another]);
  });
  it("prefers the token payment over a secondary address's native change row", () => {
    const change = { ...received, token: null, direction: "out" as const };
    expect(mergeWalletActivity([[change], [received]])).toEqual([received]);
    expect(mergeWalletActivity([[received], [change]])).toEqual([received]);
  });
  it("does not add amounts when the rows are not known to be for two different addresses", () => {
    const twenty = { ...received, token: { symbol: "TSD", propertyId: 39, amount: 20 } };
    expect(mergeWalletActivity([[received], [twenty]])).toEqual([received]);
    const same = { ...received, account: "Tmain" };
    expect(mergeWalletActivity([[same], [{ ...same }]])).toEqual([same]);
  });
  it("adds the shares when one transaction really credits both of the wallet's addresses", () => {
    const main = { ...received, account: "Tmain", token: { symbol: "TSD", propertyId: 39, amount: 9 } };
    const legacy = { ...received, account: "Tlegacy", token: { symbol: "TSD", propertyId: 39, amount: 1 } };
    expect(mergeWalletActivity([[main], [legacy]])).toEqual([
      { ...main, token: { symbol: "TSD", propertyId: 39, amount: 10 } },
    ]);
  });
  it("shows a move between the wallet's own addresses as one receipt, not a sum", () => {
    const main = { ...received, account: "Tmain" };
    const legacy = { ...received, account: "Tlegacy", direction: "out" as const };
    expect(mergeWalletActivity([[main], [legacy]])).toEqual([main]);
  });
  it("orders unique rows newest first and handles empty or undated activity", () => {
    const newer = { ...received, txid: "newer", time: 200 };
    const undated = { ...received, txid: "undated", time: null };
    expect(mergeWalletActivity([[undated, received], [newer, received]])).toEqual([newer, received, undated]);
    expect(mergeWalletActivity([])).toEqual([]);
  });
});

describe("incoming TSD waiting for confirmation", () => {
  it("counts an unconfirmed incoming TSD payment", () => {
    const pending = { ...received, confirmed: false, time: null };
    expect(pendingIncomingTsd([pending])).toBe(10);
  });
  it("does not count confirmed, outgoing, native-coin or other-token activity", () => {
    const outgoing = { ...received, confirmed: false, direction: "out" as const };
    const pop = { ...received, confirmed: false, token: { symbol: "POP", propertyId: 37, amount: 10 } };
    const native = { ...received, confirmed: false, token: null };
    expect(pendingIncomingTsd([received, outgoing, pop, native])).toBe(0);
  });
  it("adds separate pending payments and rounds their display total to cents", () => {
    const first = { ...received, confirmed: false, time: null, token: { symbol: "TSD", propertyId: 39, amount: 10.01 } };
    const second = { ...received, txid: "second", confirmed: false, time: null, token: { symbol: "TSD", propertyId: 39, amount: 0.02 } };
    expect(pendingIncomingTsd([first, second])).toBe(10.03);
  });
  it("uses the merged shares when one pending transaction pays both wallet addresses", () => {
    const main = { ...received, account: "Tmain", confirmed: false, token: { symbol: "TSD", propertyId: 39, amount: 9 } };
    const legacy = { ...received, account: "Tlegacy", confirmed: false, token: { symbol: "TSD", propertyId: 39, amount: 1 } };
    expect(pendingIncomingTsd(mergeWalletActivity([[main], [legacy]]))).toBe(10);
  });
});