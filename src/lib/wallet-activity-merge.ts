import type { ActivityRow } from "./wallet-activity-decode";

/**
 * One display row per full transaction ID. Amounts are added only when two
 * different wallet addresses were each credited the same token by that one
 * transaction; a repeated row for the same address is never added.
 */
export function mergeWalletActivity<T extends ActivityRow>(groups: readonly (readonly T[])[]): T[] {
  const unique = new Map<string, T>();
  for (const group of groups) {
    for (const tx of group) {
      const previous = unique.get(tx.txid);
      if (!previous) { unique.set(tx.txid, tx); continue; }
      // A secondary-address TXC/change row must not hide the token payment.
      if (!previous.token) { if (tx.token) unique.set(tx.txid, tx); continue; }
      const separateCredits =
        tx.token && tx.token.propertyId === previous.token.propertyId &&
        tx.direction === "in" && previous.direction === "in" &&
        !!tx.account && !!previous.account && tx.account !== previous.account;
      if (separateCredits && tx.token) {
        const amount = Math.round((previous.token.amount + tx.token.amount) * 1e8) / 1e8;
        unique.set(tx.txid, { ...previous, token: { ...previous.token, amount } });
      }
      // Otherwise keep the first address's perspective (main address first).
    }
  }
  return [...unique.values()].sort((a, b) => (b.time ?? 0) - (a.time ?? 0));
}

/** Incoming TSD still waiting for network confirmation; never part of spendable balance. */
export function pendingIncomingTsd(txs: readonly ActivityRow[]): number {
  const total = txs.reduce((sum, tx) => (
    !tx.confirmed && tx.direction === "in" && tx.token?.symbol === "TSD"
      ? sum + tx.token.amount
      : sum
  ), 0);
  return Math.round((total + Number.EPSILON) * 100) / 100;
}
