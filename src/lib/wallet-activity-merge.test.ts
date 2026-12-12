import { describe, expect, it } from "vitest";
import type { WalletTx } from "./wallet-activity.functions";
import { mergeWalletActivity } from "./wallet-activity-merge";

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
  it("preserves the main-address token perspective rather than summing two shares", () => {
    expect(mergeWalletActivity([[received], [{ ...received, token: { symbol: "TSD", propertyId: 39, amount: 20 } }]])).toEqual([received]);
  });
  it("orders unique rows newest first and handles empty or undated activity", () => {
    const newer = { ...received, txid: "newer", time: 200 };
    const undated = { ...received, txid: "undated", time: null };
    expect(mergeWalletActivity([[undated, received], [newer, received]])).toEqual([newer, received, undated]);
    expect(mergeWalletActivity([])).toEqual([]);
  });
});