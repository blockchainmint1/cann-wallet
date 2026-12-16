import { createHmac } from "node:crypto";
import { describe, expect, it } from "vitest";
import { receivingMessage, registeredForWallet } from "./tsd-receiving";
import { parseReceivingReady, receivingHeaders } from "./tsd-receiving.server";

const dest = "TnrA8dWd4eYZekRVHXZjmwMznEDsVGdpsg";
const dep = `0x${"a".repeat(40)}`;
const base = { chain: "base", tokens: [{ symbol: "USDC", contract: "0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913" }] };
const eth = { chain: "ethereum", tokens: [{ symbol: "USDC", contract: "0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48" }] };
const ok = { status: "ready", destination: dest, depositAddress: dep, networks: [eth, base], minUsd: 10, maxUsd: 500, feeBps: 100 };

describe("TSD receiving-only registration", () => {
  it("builds the exact canonical message", () => {
    expect(receivingMessage(dest, "abc12345", "2026-12-09T01:00:00.000Z")).toBe(
      "Texas Stable Dollar — permanent receiving-only registration\nProtocol: tsd-partner-deposit-v1\nBridge: https://tsd.honest.money\nPartner: cannabiscoins\n" +
      `Destination: ${dest}\nNonce: abc12345\nIssued: 2026-12-09T01:00:00.000Z`);
  });
  it("signs timestamp.rawBody as cannabiscoins", async () => {
    const h = await receivingHeaders("s3cret", '{"a":1}', 1_700_000_000_000);
    expect(h["X-Partner"]).toBe("cannabiscoins");
    expect(h["X-Timestamp"]).toBe("1700000000");
    expect(h["X-Signature"]).toBe(createHmac("sha256", "s3cret").update('1700000000.{"a":1}').digest("hex"));
  });
  it("prefers Base only when returned, otherwise Ethereum", () => {
    expect(parseReceivingReady(200, ok, dest).rail).toBe("base");
    expect(parseReceivingReady(200, { ...ok, networks: [eth] }, dest).rail).toBe("ethereum");
  });
  it("rejects pending, error and other-wallet replies", () => {
    expect(() => parseReceivingReady(202, ok, dest)).toThrow();
    expect(() => parseReceivingReady(200, { ...ok, status: "pending" }, dest)).toThrow();
    expect(() => parseReceivingReady(200, ok, "TotherWalletAddress1111111111111111")).toThrow("destination_mismatch");
    expect(() => parseReceivingReady(200, { ...ok, depositAddress: "0x123" }, dest)).toThrow();
  });
  it("rejects a wrong token contract or chain", () => {
    expect(() => parseReceivingReady(200, { ...ok, networks: [{ chain: "base", tokens: [{ symbol: "USDC", contract: dep }] }] }, dest)).toThrow("wrong_token");
    expect(() => parseReceivingReady(200, { ...ok, networks: [{ chain: "polygon", tokens: eth.tokens }] }, dest)).toThrow("no_networks");
    expect(() => parseReceivingReady(200, { ...ok, networks: undefined }, dest)).toThrow();
  });
  it("rejects missing or invalid limits and fee", () => {
    for (const bad of [{ minUsd: "10" }, { minUsd: 0 }, { maxUsd: 5 }, { feeBps: 1.5 }, { feeBps: -1 }, { feeBps: undefined }, { maxUsd: Infinity }])
      expect(() => parseReceivingReady(200, { ...ok, ...bad }, dest)).toThrow("bad_limits");
  });
  it("shows saved bank details only to the registered wallet", () => {
    expect(registeredForWallet(dest, dest)).toBe(true);
    expect(registeredForWallet(dest, "Tother")).toBe(false);
    expect(registeredForWallet(null, dest)).toBe(false);
  });
});

describe("TSD Bridge compatibility (26d3a8a)", () => {
  it("dates the approval behind the server clock, never ahead", async () => {
    const { receivingIssuedAt } = await import("./tsd-receiving");
    const now = Date.parse("2026-12-09T16:00:00.000Z");
    expect(receivingIssuedAt(now)).toBe("2026-12-09T15:59:55.000Z");
    expect(Date.parse(receivingIssuedAt(now))).toBeLessThan(now);
  });
  it("explains a wallet TSD already knows instead of a generic failure", async () => {
    const { reasonFor } = await import("./tsd-receiving.server");
    expect(reasonFor(409, { error: "binding_conflict" })).toMatch(/already set up with TSD/);
    expect(reasonFor(503, { error: "unavailable" })).toMatch(/Don't send money/);
    expect(reasonFor(429, { error: "rate_limited" })).toMatch(/Too many tries/);
  });
});
