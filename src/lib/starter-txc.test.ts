import { describe, expect, it } from "vitest";
import {
  DAILY_GRANTS, GRANT_SATS, MAX_GRANT_FEE_SATS, crossedLow, planGrant, shouldAskForStarter, starterEligibility,
} from "./starter-txc";

const ok = { configured: true, txcSats: 0, tsd: 10, fundSats: 500_000_000 };

describe("starter TXC grant rules", () => {
  it("gives exactly 0.1 TXC, at most 100 first-time grants a day", () => {
    expect(GRANT_SATS).toBe(10_000_000);
    expect(DAILY_GRANTS).toBe(100);
  });

  it("is granted to a wallet that holds TSD and has no TXC for fees", () => {
    expect(starterEligibility(ok)).toBe("ok");
  });

  it("is not sent to a fresh wallet with no TSD (no real activity yet)", () => {
    expect(starterEligibility({ ...ok, tsd: 0 })).toBe("no_activity");
    expect(starterEligibility({ ...ok, tsd: 0.99 })).toBe("no_activity");
    expect(starterEligibility({ ...ok, tsd: 1 })).toBe("ok");
  });

  it("is not sent to a wallet that already holds 0.02 TXC or more", () => {
    expect(starterEligibility({ ...ok, txcSats: 1_999_999 })).toBe("ok");
    expect(starterEligibility({ ...ok, txcSats: 2_000_000 })).toBe("has_txc");
  });

  it("never passes on an unread balance, a missing key or an empty company wallet", () => {
    expect(starterEligibility({ ...ok, configured: false })).toBe("off");
    expect(starterEligibility({ ...ok, tsd: null })).toBe("unknown_balance");
    expect(starterEligibility({ ...ok, txcSats: null })).toBe("unknown_balance");
    expect(starterEligibility({ ...ok, fundSats: null })).toBe("unknown_balance");
    expect(starterEligibility({ ...ok, tsd: Number.NaN })).toBe("unknown_balance");
    expect(starterEligibility({ ...ok, fundSats: GRANT_SATS })).toBe("fund_empty");
  });

  it("the wallet only asks when it sees TSD and too little TXC", () => {
    expect(shouldAskForStarter({ tsd: 5, txc: 0 })).toBe(true);
    expect(shouldAskForStarter({ tsd: 0, txc: 0 })).toBe(false);
    expect(shouldAskForStarter({ tsd: 5, txc: 0.02 })).toBe(false);
    expect(shouldAskForStarter({ tsd: null, txc: 0 })).toBe(false);
    expect(shouldAskForStarter({ tsd: 5, txc: null })).toBe(false);
  });

  it("plans one payment of the grant with change back and a capped fee", () => {
    const p = planGrant([{ txid: "a", vout: 0, value: 100_000_000 }]);
    expect(p).not.toBeNull();
    expect(p!.coins).toHaveLength(1);
    expect(p!.feeSats).toBe(2260);
    expect(p!.changeSats).toBe(100_000_000 - GRANT_SATS - 2260);
    expect(p!.feeSats).toBeLessThanOrEqual(MAX_GRANT_FEE_SATS);
  });

  it("refuses to plan when the company wallet cannot cover the grant or the fee would pass the cap", () => {
    expect(planGrant([])).toBeNull();
    expect(planGrant([{ txid: "a", vout: 0, value: GRANT_SATS }])).toBeNull();
    const crumbs = Array.from({ length: 200 }, (_, i) => ({ txid: `t${i}`, vout: 0, value: 60_000 }));
    expect(planGrant(crumbs)).toBeNull();
    // Leftover just under a coin's minimum goes to the fee, still under the cap.
    const tight = planGrant([{ txid: "a", vout: 0, value: GRANT_SATS + 2260 + 9_000 }]);
    expect(tight).toEqual({ coins: [{ txid: "a", vout: 0, value: GRANT_SATS + 2260 + 9_000 }], feeSats: 11_260, changeSats: 0 });
  });

  it("alerts once when the company wallet drops below 2 TXC", () => {
    expect(crossedLow(205_000_000, 195_000_000)).toBe(true);
    expect(crossedLow(195_000_000, 185_000_000)).toBe(false);
    expect(crossedLow(400_000_000, 390_000_000)).toBe(false);
  });
});
