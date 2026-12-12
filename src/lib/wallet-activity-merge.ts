import type { WalletTx } from "./wallet-activity.functions";

/** One display row per full transaction ID; never sum address-specific amounts. */
export function mergeWalletActivity(groups: readonly (readonly WalletTx[])[]): WalletTx[] {
  const unique = new Map<string, WalletTx>();
  for (const group of groups) {
    for (const tx of group) {
      const previous = unique.get(tx.txid);
      // A secondary-address TXC/change row must not hide the token payment.
      // Otherwise keep the first address's perspective (main address first).
      if (!previous || (!previous.token && tx.token)) unique.set(tx.txid, tx);
    }
  }
  return [...unique.values()].sort((a, b) => (b.time ?? 0) - (a.time ?? 0));
}