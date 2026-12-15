/**
 * Starter TXC: a one-time 0.1 TXC gift from a small company wallet so a wallet
 * that has received TSD can pay its first network fees. Pure rules only.
 */
export const STARTER_TXC_ACTION = "starter-txc";
/** 0.1 TXC, the amount Bobby approved (Dec 15 2026). */
export const GRANT_SATS = 10_000_000;
/** A wallet already holding this much TXC (0.02) can pay its own fees. */
export const NEEDS_BELOW_SATS = 2_000_000;
/** "Real activity": the wallet's own address holds at least this much TSD. */
export const MIN_TSD = 1;
/** Ceilings on first-time grants, enforced in the database. 100 a day is 10 TXC. */
export const DAILY_GRANTS = 100;
export const PER_MINUTE_GRANTS = 5;
/** The network fee the company wallet may pay for one grant, at most. */
export const MAX_GRANT_FEE_SATS = 50_000;
/** Below 2 TXC the company wallet is running low. */
export const LOW_BALANCE_SATS = 200_000_000;
const FEE_SATS_PER_VBYTE = 10;
const DUST_SATS = 10_000;

export type StarterRefusal = "off" | "has_txc" | "no_activity" | "unknown_balance" | "fund_empty";

/** Server-side decision from balances the server read itself. Unknown never passes. */
export function starterEligibility(a: {
  configured: boolean;
  txcSats: number | null;
  tsd: number | null;
  fundSats: number | null;
}): "ok" | StarterRefusal {
  if (!a.configured) return "off";
  if (a.txcSats == null || a.tsd == null || a.fundSats == null) return "unknown_balance";
  if (!Number.isFinite(a.txcSats) || !Number.isFinite(a.tsd) || !Number.isFinite(a.fundSats)) return "unknown_balance";
  if (a.txcSats >= NEEDS_BELOW_SATS) return "has_txc";
  if (a.tsd < MIN_TSD) return "no_activity";
  if (a.fundSats < GRANT_SATS + MAX_GRANT_FEE_SATS) return "fund_empty";
  return "ok";
}

/** Wallet-side hint only: is it worth asking the server? The server decides. */
export function shouldAskForStarter(a: { tsd: number | null; txc: number | null }): boolean {
  return a.tsd != null && a.txc != null && a.tsd >= MIN_TSD && Math.round(a.txc * 1e8) < NEEDS_BELOW_SATS;
}

export type Coin = { txid: string; vout: number; value: number };
export type GrantPlan = { coins: Coin[]; feeSats: number; changeSats: number };

/** Choose company-wallet coins for exactly one grant. Null when it cannot be paid safely. */
export function planGrant(coins: readonly Coin[], grantSats: number = GRANT_SATS): GrantPlan | null {
  const sorted = [...coins].filter((c) => Number.isInteger(c.value) && c.value > 0).sort((a, b) => b.value - a.value);
  const used: Coin[] = [];
  let total = 0;
  for (const c of sorted) {
    used.push(c);
    total += c.value;
    const fee = (10 + 148 * used.length + 34 * 2) * FEE_SATS_PER_VBYTE;
    if (fee > MAX_GRANT_FEE_SATS) return null;
    if (total >= grantSats + fee) {
      const change = total - grantSats - fee;
      // Change too small to be a coin is left to the network fee, never above the fee cap.
      if (change < DUST_SATS) return fee + change > MAX_GRANT_FEE_SATS ? null : { coins: used, feeSats: fee + change, changeSats: 0 };
      return { coins: used, feeSats: fee, changeSats: change };
    }
  }
  return null;
}

/** True when a grant took the company wallet from healthy to low, so one alert is sent. */
export function crossedLow(beforeSats: number, afterSats: number): boolean {
  return beforeSats >= LOW_BALANCE_SATS && afterSats < LOW_BALANCE_SATS;
}

export type StarterResult =
  | { status: "sent"; txid: string; amountTxc: number }
  | { status: "already" }
  | { status: "pending" }
  | { status: "not_now"; reason: StarterRefusal | "day_full" | "busy" | "failed" };
