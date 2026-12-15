// Starter TXC — server-only. A small, separate company wallet pays one 0.1 TXC
// gift per wallet address. Its key is derived from STARTER_TXC_SEED and never
// leaves this module; it is not the POP rewards key and holds no TSD.
import { createHmac } from "node:crypto";
import * as bitcoin from "bitcoinjs-lib";
import { ECPairFactory } from "ecpair";
import * as ecc from "@bitcoinerlab/secp256k1";
import { TXC_NETWORK, broadcast, getAddressBalanceSats, getTxHex, getUtxos, rpc } from "./txc.server";
import {
  DAILY_GRANTS, GRANT_SATS, LOW_BALANCE_SATS, PER_MINUTE_GRANTS, crossedLow, planGrant, starterEligibility,
  type StarterResult,
} from "./starter-txc";

bitcoin.initEccLib(ecc);
const ECPair = ECPairFactory(ecc);
type Admin = Awaited<ReturnType<typeof import("./nfc-card.server").admin>>;

function fundKey() {
  const seed = process.env.STARTER_TXC_SEED;
  if (!seed || seed.length < 32) return null;
  for (let i = 0; i < 8; i++) {
    const priv = createHmac("sha256", seed).update(`nectargive-starter-txc-v1|${i}`).digest();
    if (!ecc.isPrivate(priv)) continue;
    const keyPair = ECPair.fromPrivateKey(priv, { network: TXC_NETWORK });
    const { address } = bitcoin.payments.p2pkh({ pubkey: Buffer.from(keyPair.publicKey), network: TXC_NETWORK });
    if (address) return { keyPair, address };
  }
  return null;
}

/** The company wallet's public address, or null when the grant is not set up. */
export function starterFundAddress(): string | null {
  return fundKey()?.address ?? null;
}

async function totalSats(address: string): Promise<number | null> {
  try {
    const b = await getAddressBalanceSats(address);
    return b.confirmed + b.unconfirmed;
  } catch {
    return null;
  }
}

async function tsdBalance(address: string): Promise<number | null> {
  // 39 is the TSD property the wallet itself pins for signing; a different configured id never counts.
  if (process.env.TXC_TSD_TOKEN_ID !== "39") return null;
  try {
    const r = await rpc<{ balance: string }>("omni_getbalance", [address, 39]);
    const n = Number(r?.balance);
    return Number.isFinite(n) ? n : null;
  } catch {
    return null;
  }
}

export async function starterStatus(sb: Admin) {
  const address = starterFundAddress();
  const day = new Date().toISOString().slice(0, 10);
  const { count } = await sb.from("starter_txc_grants").select("address", { count: "exact", head: true }).eq("day", day).in("status", ["pending", "sent"]);
  const sats = address ? await totalSats(address) : null;
  return {
    configured: Boolean(address),
    fundAddress: address,
    fundBalanceTxc: sats == null ? null : sats / 1e8,
    low: sats == null ? null : sats < LOW_BALANCE_SATS,
    grantTxc: GRANT_SATS / 1e8,
    grantsToday: count ?? null,
    dailyLimit: DAILY_GRANTS,
  };
}

async function withFundLock<T>(sb: Admin, fn: () => Promise<T>): Promise<T | "busy"> {
  const holder = crypto.randomUUID();
  const deadline = Date.now() + 12_000;
  for (;;) {
    const { data, error } = await sb.rpc("acquire_starter_txc_lock", { p_holder: holder, p_ttl_seconds: 60 });
    if (error) return "busy";
    if (data === true) break;
    if (Date.now() > deadline) return "busy";
    await new Promise((r) => setTimeout(r, 1000));
  }
  try {
    return await fn();
  } finally {
    try { await sb.rpc("release_starter_txc_lock", { p_holder: holder }); } catch { /* the lock expires by itself */ }
  }
}

async function txKnown(txid: string): Promise<boolean> {
  try { return (await getTxHex(txid)).length > 0; } catch { return false; }
}

/**
 * Finish a claimed grant. A transaction is signed at most once per grant and
 * saved before it is broadcast; every retry re-sends that same transaction, so
 * an address can never be paid twice.
 */
async function settle(sb: Admin, address: string): Promise<StarterResult> {
  const fund = fundKey();
  if (!fund) return { status: "not_now", reason: "off" };
  const done = await withFundLock(sb, async (): Promise<StarterResult> => {
    const { data: row } = await sb.from("starter_txc_grants").select("status, txid, raw_tx, amount_sats").eq("address", address).maybeSingle();
    if (!row) return { status: "not_now", reason: "failed" };
    if (row.status === "sent") return { status: "already" };
    if (row.status !== "pending") return { status: "not_now", reason: "failed" };
    let txid = row.txid;
    let raw = row.raw_tx;
    const before = await totalSats(fund.address);
    if (!txid || !raw) {
      // Nothing was ever signed for this grant: build it now.
      let built: { txid: string; raw: string };
      try {
        if (Number(row.amount_sats) !== GRANT_SATS) throw new Error("amount");
        const plan = planGrant(await getUtxos(fund.address));
        if (!plan) throw new Error("no plan");
        const psbt = new bitcoin.Psbt({ network: TXC_NETWORK });
        for (const c of plan.coins) {
          psbt.addInput({ hash: c.txid, index: c.vout, nonWitnessUtxo: Buffer.from(await getTxHex(c.txid), "hex") });
        }
        psbt.addOutput({ address, value: BigInt(GRANT_SATS) });
        if (plan.changeSats > 0) psbt.addOutput({ address: fund.address, value: BigInt(plan.changeSats) });
        const signer: bitcoin.Signer = { publicKey: Buffer.from(fund.keyPair.publicKey), sign: (h: Buffer) => Buffer.from(fund.keyPair.sign(h)) };
        for (let i = 0; i < plan.coins.length; i++) psbt.signInput(i, signer);
        psbt.finalizeAllInputs();
        const tx = psbt.extractTransaction();
        built = { txid: tx.getId(), raw: tx.toHex() };
      } catch (e) {
        console.error("[starter-txc] could not prepare a grant:", e instanceof Error ? e.message : "error");
        await sb.rpc("starter_txc_mark_failed", { p_address: address });
        return { status: "not_now", reason: "failed" };
      }
      const { data: saved } = await sb.rpc("starter_txc_record_tx", { p_address: address, p_txid: built.txid, p_raw: built.raw });
      if (saved !== true) return { status: "pending" };
      txid = built.txid;
      raw = built.raw;
    } else if (await txKnown(txid)) {
      await sb.rpc("starter_txc_mark_sent", { p_address: address, p_txid: txid });
      return { status: "already" };
    }
    try {
      const sent = await broadcast(raw);
      if (sent.trim() !== txid) throw new Error("unexpected reply");
    } catch {
      // The network may or may not have it. Keep the grant pending; the same transaction is retried later.
      if (!(await txKnown(txid))) return { status: "pending" };
    }
    await sb.rpc("starter_txc_mark_sent", { p_address: address, p_txid: txid });
    if (before != null && crossedLow(before, before - GRANT_SATS)) {
      try {
        const { sendTelegramMessage, SIGNUPS_CHAT_ID } = await import("./telegram.server");
        await sendTelegramMessage({ chatId: SIGNUPS_CHAT_ID, text: `CannabisCoins starter TXC wallet is below ${LOW_BALANCE_SATS / 1e8} TXC. Top up ${fund.address} to keep new wallets covered.` });
      } catch { /* an alert never blocks a grant */ }
    }
    return { status: "sent", txid, amountTxc: GRANT_SATS / 1e8 };
  });
  return done === "busy" ? { status: "pending" } : done;
}

/** One grant per wallet address, after the server itself has seen TSD there and too little TXC. */
export async function claimStarter(sb: Admin, address: string): Promise<StarterResult> {
  const fundAddress = starterFundAddress();
  if (!fundAddress) return { status: "not_now", reason: "off" };
  if (address === fundAddress) return { status: "not_now", reason: "has_txc" };
  const { data: row } = await sb.from("starter_txc_grants").select("status").eq("address", address).maybeSingle();
  if (row?.status === "sent") return { status: "already" };
  if (row?.status === "pending") return settle(sb, address);
  const [txcSats, tsd, fundSats] = await Promise.all([totalSats(address), tsdBalance(address), totalSats(fundAddress)]);
  const verdict = starterEligibility({ configured: true, txcSats, tsd, fundSats });
  if (verdict !== "ok") return { status: "not_now", reason: verdict };
  const { data: claim, error } = await sb.rpc("claim_starter_txc_grant", {
    p_address: address, p_amount: GRANT_SATS, p_daily: DAILY_GRANTS, p_minute: PER_MINUTE_GRANTS,
  });
  if (error) return { status: "not_now", reason: "failed" };
  if (claim === "day_full" || claim === "busy") return { status: "not_now", reason: claim };
  if (claim !== "ok" && claim !== "exists") return { status: "not_now", reason: "failed" };
  return settle(sb, address);
}
