/**
 * A token amount written in a transaction is only a claim: anyone can
 * broadcast one. History and the "on the way" notice show an amount only
 * after the token network backs it. Display only; balances are read separately.
 */
import type { ActivityRow, OmniDecoded } from "./wallet-activity-decode";

export type TokenReaders = {
  /** True only when the token network reports this confirmed transfer as valid. Null when it cannot say. */
  confirmedValid(txid: string, propertyId: number): Promise<boolean | null>;
  /** The sender's available token units right now, or null when unreadable. */
  senderUnits(sender: string, propertyId: number): Promise<bigint | null>;
};

/** Exact units from the node's decimal balance text ("19.64000000" or "12"). */
export function balanceUnits(balance: unknown, divisible: boolean): bigint | null {
  if (typeof balance !== "string" || !/^\d+(\.\d{1,8})?$/.test(balance)) return null;
  const [whole, frac = ""] = balance.split(".");
  if (!divisible) return /^0*$/.test(frac) ? BigInt(whole) : null;
  return BigInt(whole) * 100_000_000n + BigInt(frac.padEnd(8, "0"));
}

const withoutToken = <T extends ActivityRow>(row: T): T => ({ ...row, token: null });

export async function verifyActivityTokens<T extends ActivityRow>(
  items: readonly { row: T; omni: OmniDecoded | null }[],
  read: TokenReaders,
): Promise<T[]> {
  const confirmed = await Promise.all(
    items.map(({ row, omni }) =>
      row.token && omni && row.confirmed
        ? read.confirmedValid(row.txid, omni.propertyId).catch(() => null)
        : null,
    ),
  );
  // Several waiting payments from one sender share that sender's funds once.
  const remaining = new Map<string, bigint | null>();
  const out: T[] = [];
  for (const [i, { row, omni }] of items.entries()) {
    if (!row.token) { out.push(row); continue; }
    if (!omni) { out.push(withoutToken(row)); continue; }
    if (row.confirmed) { out.push(confirmed[i] === true ? row : withoutToken(row)); continue; }
    // Our own waiting send: only this wallet can sign it, and it is never counted as incoming.
    if (row.direction === "out") { out.push(row); continue; }
    if (!omni.sender || omni.amount <= 0n) { out.push(withoutToken(row)); continue; }
    const key = `${omni.sender}|${omni.propertyId}`;
    if (!remaining.has(key)) {
      remaining.set(key, await read.senderUnits(omni.sender, omni.propertyId).catch(() => null));
    }
    const left = remaining.get(key) ?? null;
    if (left !== null && left >= omni.amount) {
      remaining.set(key, left - omni.amount);
      out.push(row);
    } else {
      out.push(withoutToken(row));
    }
  }
  return out;
}
