/**
 * Public (unauthenticated) activity + rewards reads for a non-custodial wallet
 * address. Everything here is either already public on the TXC explorer or is
 * keyed to the address the caller already controls.
 */
import { createServerFn } from "@tanstack/react-start";
import { z } from "zod";
import { activityRow, decodeOmni, type ActivityRow, type MempoolTx } from "./wallet-activity-decode";
import { verifyActivityTokens } from "./wallet-activity-verify";
import { tokenReaders } from "./wallet-activity-verify.server";

const MEMPOOL_BASE = "https://mempool.texitcoin.org/api";

const Input = z.object({
  address: z.string().min(20).max(64).regex(/^[A-Za-z0-9]+$/),
});

export type WalletTx = ActivityRow;

export type WalletReward = {
  id: string;
  amount: number;
  source: string;
  /** Store name captured at award time, e.g. "Purchase @ honest.money". */
  label: string | null;
  source_id: string | null;
  status: string;
  tx_hash: string | null;
  created_at: string;
};

export type WalletRank = {
  rank: number | null;
  total: number | null;
  awarded: number | null;
};

const divisibleCache = new Map<number, boolean>([[37, false]]);

async function isDivisible(id: number): Promise<boolean> {
  const hit = divisibleCache.get(id);
  if (hit !== undefined) return hit;
  try {
    const url = process.env.TXC_RPC_URL ?? process.env.TXC_RPC_ADDRESS;
    const user = process.env.TXC_RPC_USER;
    const pass = process.env.TXC_RPC_PASS;
    if (!url || !user || !pass) return true;
    const res = await fetch(url.startsWith("http") ? url : `https://${url}`, {
      method: "POST",
      headers: { "content-type": "text/plain", authorization: "Basic " + btoa(`${user}:${pass}`) },
      body: JSON.stringify({ jsonrpc: "1.0", id: "cp", method: "omni_getproperty", params: [id] }),
    });
    const j = (await res.json()) as { result?: { divisible?: boolean } };
    const d = j.result?.divisible !== false;
    divisibleCache.set(id, d);
    return d;
  } catch {
    return true;
  }
}

/** Recent native-chain transactions for an address (public explorer data). */
export const getAddressActivity = createServerFn({ method: "POST" })
  .inputValidator((input) => Input.parse(input))
  .handler(async ({ data }): Promise<{ txs: WalletTx[] }> => {
    try {
      const res = await fetch(`${MEMPOOL_BASE}/address/${data.address}/txs`);
      if (!res.ok) return { txs: [] };
      const json = (await res.json()) as MempoolTx[];
      const addr = data.address;
      const list = (json ?? []).slice(0, 25);
      const decoded = list.map(decodeOmni);
      const ids = [...new Set(decoded.filter(Boolean).map((o) => o!.propertyId))];
      const div = new Map(await Promise.all(ids.map(async (id) => [id, await isDivisible(id)] as const)));
      const rows = list.map((tx, i) => {
        const o = decoded[i] ?? null;
        return { row: activityRow(tx, addr, o, !o || div.get(o.propertyId) !== false), omni: o };
      });
      // An amount written in a transaction is only a claim until the token network backs it.
      const txs: WalletTx[] = await verifyActivityTokens(rows, tokenReaders(isDivisible));
      return { txs };
    } catch (e) {
      console.error("[getAddressActivity]", e);
      return { txs: [] };
    }
  });

/** Reward history + POP leaderboard rank for an address. */
export const getAddressRewards = createServerFn({ method: "POST" })
  .inputValidator((input) => Input.parse(input))
  .handler(
    async ({ data }): Promise<{ rewards: WalletReward[]; rank: WalletRank }> => {
      const { supabaseAdmin } = await import("@/integrations/supabase/client.server");

      const [rewardsRes, rankRes] = await Promise.all([
        supabaseAdmin
          .from("pop_awards")
          .select("id, amount, source, source_id, label, status, tx_hash, created_at")
          .ilike("wallet_address", data.address)
          .order("created_at", { ascending: false })
          .limit(50),
        supabaseAdmin.rpc("pop_address_rank", { _address: data.address }),
      ]);

      if (rewardsRes.error) console.error("[getAddressRewards] rewards", rewardsRes.error);
      if (rankRes.error) console.error("[getAddressRewards] rank", rankRes.error);

      const row = (rankRes.data as unknown as
        | { rank: number; total: number; balance: number }[]
        | null)?.[0];

      return {
        rewards: (rewardsRes.data ?? []) as WalletReward[],
        rank: {
          rank: row ? Number(row.rank) : null,
          total: row ? Number(row.total) : null,
          awarded: row ? Number(row.balance) : null,
        },
      };
    },
  );
