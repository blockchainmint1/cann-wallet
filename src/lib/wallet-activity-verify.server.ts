/** Token-network reads that back the amounts shown in wallet history. Server only. */
import { balanceUnits, type TokenReaders } from "./wallet-activity-verify";

async function call<T>(method: string, params: unknown[], path = ""): Promise<T> {
  const url = process.env.TXC_RPC_URL ?? process.env.TXC_RPC_ADDRESS;
  const user = process.env.TXC_RPC_USER;
  const pass = process.env.TXC_RPC_PASS;
  if (!url || !user || !pass) throw new Error("TXC RPC not configured");
  const base = (url.startsWith("http") ? url : `https://${url}`).replace(/\/+$/, "");
  const res = await fetch(base + path, {
    method: "POST",
    headers: { "content-type": "text/plain", authorization: "Basic " + btoa(`${user}:${pass}`) },
    body: JSON.stringify({ jsonrpc: "1.0", id: "cp", method, params }),
    signal: AbortSignal.timeout(6000),
  });
  const json = (await res.json()) as { result: T; error: { message: string } | null };
  if (json.error) throw new Error(`rpc ${method} failed`);
  return json.result;
}

// This node answers transaction lookups only on a wallet path; the answer is the same for any loaded wallet.
let walletPath: string | null = null;
async function txPath(): Promise<string> {
  if (walletPath !== null) return walletPath;
  const names = await call<string[]>("listwallets", []);
  if (!names?.length) throw new Error("no wallet path");
  walletPath = `/wallet/${encodeURIComponent(names[0]!)}`;
  return walletPath;
}

// A confirmed transfer's validity does not change, so definite answers are kept.
const settled = new Map<string, boolean>();

export function tokenReaders(isDivisible: (propertyId: number) => Promise<boolean>): TokenReaders {
  return {
    async confirmedValid(txid, propertyId) {
      const hit = settled.get(txid);
      if (hit !== undefined) return hit;
      try {
        const tx = await call<{ valid?: boolean; propertyid?: number; confirmations?: number }>(
          "omni_gettransaction", [txid], await txPath(),
        );
        if (!tx || typeof tx.valid !== "boolean" || !((tx.confirmations ?? 0) >= 1)) return null;
        const ok = tx.valid && (tx.propertyid === undefined || tx.propertyid === propertyId);
        if (settled.size > 5000) settled.clear();
        settled.set(txid, ok);
        return ok;
      } catch {
        return null;
      }
    },
    async senderUnits(sender, propertyId) {
      try {
        const r = await call<{ balance?: string }>("omni_getbalance", [sender, propertyId]);
        return balanceUnits(r?.balance, await isDivisible(propertyId));
      } catch {
        return null;
      }
    },
  };
}
