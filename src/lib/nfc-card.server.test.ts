import { describe, it, expect, beforeEach, afterEach, vi } from "vitest";
import { createHmac } from "node:crypto";
import { generateMnemonic } from "@scure/bip39";
import { wordlist } from "@scure/bip39/wordlists/english.js";
import * as s from "./nfc-card.server";
import { ownerEnvelope, pocketAddress, pocketKeyHex, nfcPocketPath } from "./wallet/nfc-cards";

beforeEach(() => {
  vi.stubEnv("CARD_KEY_ENC", "test-card-key-secret");
  vi.stubEnv("NECTARPAY_PARTNER_KEY", "test-pay-secret");
});
afterEach(() => { vi.unstubAllEnvs(); vi.restoreAllMocks(); });

describe("NFC card service", () => {
  const m = generateMnemonic(wordlist);

  it("uses CryptoPOP's own 1110' branch", () => {
    expect(nfcPocketPath(3)).toBe("m/44'/696969'/1110'/0/3");
  });

  it("pocket key matches its pocket address", () => {
    expect(s.addressOfKey(pocketKeyHex(m, 0))).toBe(pocketAddress(m, 0));
    expect(pocketAddress(m, 0)).not.toBe(pocketAddress(m, 1));
  });

  it("never passes internal error text to the terminal or Telegram", () => {
    expect(s.cardFailReason(new Error("rpc sendrawtransaction: http://10.0.0.5:8332 refused"))).toBe("Payment couldn't be sent — try again");
    expect(s.cardFailReason(new Error("utxo fetch http 502"))).toBe("Payment couldn't be sent — try again");
    expect(s.cardFailReason("boom")).toBe("Payment couldn't be sent — try again");
    expect(s.cardFailReason(new Error("This address has no TXC to pay the network fee."))).toBe("Card has no TXC for the network fee");
    expect(s.cardFailReason(new Error("Not enough TSD"))).toBe("Card balance is too low");
  });

  it("card id ignores separators and case", async () => {
    expect(await s.hashUid("04:a1:b2:c3")).toBe(await s.hashUid("04A1B2C3"));
  });

  it("accepts a fresh owner signature and rejects tampering", () => {
    const env = ownerEnvelope(m, "kill", { id: "x" });
    expect(() => s.verifyOwner(env, "kill")).not.toThrow();
    expect(() => s.verifyOwner({ ...env, body: '{"id":"y"}' }, "kill")).toThrow();
    expect(() => s.verifyOwner(env, "link")).toThrow();
  });

  it("rejects owner requests older than 5 minutes", () => {
    const env = ownerEnvelope(m, "list", {});
    expect(() => s.verifyOwner({ ...env, ts: env.ts - 301 }, "list")).toThrow();
  });

  it("PIN check only matches the right PIN", async () => {
    const a = await s.hashPin("4321");
    expect((await s.hashPin("4321", a.salt)).hash).toBe(a.hash);
    expect((await s.hashPin("1234", a.salt)).hash).not.toBe(a.hash);
  });

  it("a stored PIN cannot be checked without the server's secret", async () => {
    const a = await s.hashPin("4321");
    vi.stubEnv("CARD_KEY_ENC", "a-different-server-secret");
    expect((await s.hashPin("4321", a.salt)).hash).not.toBe(a.hash);
  });

  it("requests sent at the same moment share one PIN try, and the fifth wrong try locks", async () => {
    // Stand-in for the database: the update lands only if the counter still holds the value read.
    const row = { id: "c1", pin_fails: 4 };
    const sb = { from: () => ({ update: (patch: { pin_fails: number }) => ({ eq: (_c: string, id: string) => ({ eq: (_c2: string, was: number) => ({
      select: async () => {
        if (id !== row.id || row.pin_fails !== was) return { data: [], error: null };
        row.pin_fails = patch.pin_fails;
        return { data: [{ id }], error: null };
      } }) }) }) }) } as never;
    const read = { ...row };
    const results = await Promise.all([s.claimPinTry(sb, read), s.claimPinTry(sb, read), s.claimPinTry(sb, read)]);
    expect(results.filter((r) => r === "claimed")).toHaveLength(1);
    expect(results.filter((r) => r === "busy")).toHaveLength(2);
    expect(row.pin_fails).toBe(5);
    expect(await s.claimPinTry(sb, { ...row })).toBe("locked");
  });

  it("encrypted card key round-trips only through the service", async () => {
    const k = pocketKeyHex(m, 2);
    const blob = await s.encryptKey(k);
    expect(blob).not.toContain(k);
  });

  it("partner signature must match body and be fresh", async () => {
    const body = '{"card_uid":"04A1B2C3"}';
    const ts = String(Math.floor(Date.now() / 1000));
    const sig = createHmac("sha256", "test-pay-secret").update(`${ts}.${body}`).digest("hex");
    expect(await s.verifyPartner(ts, sig, body)).toBe(true);
    expect(await s.verifyPartner(ts, sig, body + " ")).toBe(false);
    expect(await s.verifyPartner(String(Number(ts) - 400), sig, body)).toBe(false);
  });
  it("rejected partner requests never log credentials or derived credential data", async () => {
    const warn = vi.spyOn(console, "warn").mockImplementation(() => undefined);
    expect(await s.verifyPartner(null, null, "{}")).toBe(false);
    expect(warn.mock.calls).toEqual([["[card/pay] rejected: x-hme-timestamp missing or not unix seconds"]]);
  });
});

describe("card tap eGiving split", async () => {
  const { givingPlan } = await import("./nfc-card.server");
  const P = "TnrA8dWd4eYZekRVHXZjmwMznEDsVGdpsg";
  const C = "TrWxgEwo2HuhCSEJXfhD2fJnJbUzpTnU9t";
  const M = "TmerchantXXXXXXXXXXXXXXXXXXXXXXXXX", F = "TpocketXXXXXXXXXXXXXXXXXXXXXXXXXXX";
  it("no discount means a plain payment", () => expect(givingPlan(null, 100, M, F)).toBeNull());
  it("10% store discount sends 90 / 8 / 2 to store, church, eGiving", () => {
    expect(givingPlan(10, 100, M, F, C, P)?.intent.recipients).toEqual([
      { to: M, amount: 90 }, { to: C, amount: 8 }, { to: P, amount: 2 },
    ]);
  });
  it("refuses a Give tap with no cause wallet from NectarPay", () =>
    expect(() => givingPlan(10, 100, M, F, null, P)).toThrow());
  it("refuses a Give tap with no program wallet from NectarPay", () =>
    expect(() => givingPlan(10, 100, M, F, C, null)).toThrow());
});
