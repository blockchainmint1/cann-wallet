// Server-only client for TSD Bridge's receiving-only registration. Inert until
// TSD_PARTNER_SECRET (the cannabiscoins partner credential) is set and the bridge answers
// "ready"; every other reply fails closed and the popup fallback stays in use.
import { TSD_RECEIVING_ORIGIN, TSD_RECEIVING_PARTNER } from "./tsd-receiving";

const BASE = `${TSD_RECEIVING_ORIGIN}/api/public/partner/v1`;
const EVM = /^0x[a-fA-F0-9]{40}$/;
/** Native USDC (Circle's published contract addresses). */
const NATIVE_USDC: Record<Rail, string> = {
  base: "0x833589fcd6edb6e08f4c7c32d4f71b54bda02913",
  ethereum: "0xa0b86991c6218b36c1d19d4a2e9eb0ce3606eb48",
};

export type Rail = "base" | "ethereum";
export type ReceivingReady = { depositAddress: string; rail: Rail; rails: Rail[]; minUsd: number; maxUsd: number; feeBps: number };
export type ReceivingResult = ({ ok: true } & ReceivingReady) | { ok: false; reason: string; code?: string };

export const receivingConfigured = () => Boolean(process.env["TSD_PARTNER_SECRET"]);

async function hmacHex(key: string, body: string): Promise<string> {
  const e = new TextEncoder();
  const k = await crypto.subtle.importKey("raw", e.encode(key), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  return Array.from(new Uint8Array(await crypto.subtle.sign("HMAC", k, e.encode(body))), (b) => b.toString(16).padStart(2, "0")).join("");
}

/** X-Signature covers `${timestamp}.${rawBody}`; a GET signs an empty body. */
export async function receivingHeaders(secret: string, rawBody: string, now = Date.now()): Promise<Record<string, string>> {
  const ts = String(Math.floor(now / 1000));
  return { Accept: "application/json", "X-Partner": TSD_RECEIVING_PARTNER, "X-Timestamp": ts, "X-Signature": await hmacHex(secret, `${ts}.${rawBody}`) };
}

/** Accept only a complete "ready" reply bound to the destination we asked for. */
export function parseReceivingReady(status: number, raw: unknown, destination: string): ReceivingReady {
  const r = raw as Record<string, unknown> | null;
  if (status !== 200 || !r || r["status"] !== "ready") throw new Error("not_ready");
  if (r["destination"] !== destination) throw new Error("destination_mismatch");
  const depositAddress = r["depositAddress"];
  if (typeof depositAddress !== "string" || !EVM.test(depositAddress)) throw new Error("bad_deposit_address");
  if (!Array.isArray(r["networks"])) throw new Error("no_networks");
  const rails = new Set<Rail>();
  for (const n of r["networks"]) {
    const x = n as Record<string, unknown> | null;
    const chain = x?.["chain"];
    if (chain !== "base" && chain !== "ethereum") continue;
    if (!Array.isArray(x?.["tokens"])) throw new Error("bad_network");
    for (const t of x["tokens"] as unknown[]) {
      const y = t as Record<string, unknown> | null;
      if (typeof y?.["symbol"] !== "string" || y["symbol"].toUpperCase() !== "USDC") continue;
      if (typeof y["contract"] !== "string" || y["contract"].toLowerCase() !== NATIVE_USDC[chain]) throw new Error("wrong_token");
      rails.add(chain);
    }
  }
  const rail: Rail | null = rails.has("base") ? "base" : rails.has("ethereum") ? "ethereum" : null;
  if (!rail) throw new Error("no_networks");
  const minUsd = r["minUsd"], maxUsd = r["maxUsd"], feeBps = r["feeBps"];
  if (typeof minUsd !== "number" || typeof maxUsd !== "number" || typeof feeBps !== "number") throw new Error("bad_limits");
  if (!Number.isFinite(minUsd) || !Number.isFinite(maxUsd) || minUsd <= 0 || maxUsd < minUsd) throw new Error("bad_limits");
  if (!Number.isInteger(feeBps) || feeBps < 0 || feeBps > 10_000) throw new Error("bad_limits");
  return { depositAddress, rail, rails: [...rails], minUsd, maxUsd, feeBps };
}

const OFF = "Automatic TSD delivery isn't switched on yet.";
const REASONS: Record<string, string> = {
  partner_auth: "TSD Bridge didn't recognise CannabisCoins.",
  partner_disabled: OFF,
  bad_signature: "Your wallet's approval didn't check out. Try again.",
  replay: "That approval was already used. Try again.",
  binding_conflict: "This wallet is already set up with TSD another way, so one-tap delivery can't be added to it. Nothing was changed.",
  unavailable: "TSD Bridge isn't ready to receive right now. Don't send money yet.",
  rate_limited: "Too many tries. Wait a minute and try again.",
};
export function reasonFor(status: number, raw: unknown): string {
  const code = (raw as { error?: unknown } | null)?.error;
  if (typeof code === "string" && REASONS[code]) return REASONS[code];
  if (status === 404) return OFF;
  if (status === 429) return "Too many tries. Wait a minute and try again.";
  return "TSD Bridge couldn't set up delivery right now.";
}

export async function getReceivingNonce(): Promise<{ nonce: string } | { reason: string }> {
  const secret = process.env["TSD_PARTNER_SECRET"];
  if (!secret) return { reason: OFF };
  try {
    const res = await fetch(`${BASE}/nonce`, { headers: await receivingHeaders(secret, ""), signal: AbortSignal.timeout(15_000) });
    const raw = (await res.json().catch(() => null)) as { nonce?: unknown } | null;
    if (!res.ok) return { reason: reasonFor(res.status, raw) };
    if (typeof raw?.nonce !== "string" || !/^[A-Za-z0-9_-]{8,128}$/.test(raw.nonce)) return { reason: "TSD Bridge sent something unexpected." };
    return { nonce: raw.nonce };
  } catch {
    return { reason: "TSD Bridge didn't answer. Try again in a minute." };
  }
}

export async function registerReceiving(input: { destination: string; nonce: string; issuedAt: string; message: string; signature: string }): Promise<ReceivingResult> {
  const secret = process.env["TSD_PARTNER_SECRET"];
  if (!secret) return { ok: false, reason: OFF };
  // Exactly these five fields, and the exact string that is signed is the one sent.
  const body = JSON.stringify({ destination: input.destination, nonce: input.nonce, issuedAt: input.issuedAt, message: input.message, signature: input.signature });
  try {
    const res = await fetch(`${BASE}/deposit-address`, {
      method: "POST", headers: { ...(await receivingHeaders(secret, body)), "Content-Type": "application/json" }, body,
      signal: AbortSignal.timeout(15_000),
    });
    const raw = await res.json().catch(() => null);
    if (res.status !== 200) { console.warn("[tsd receiving] not ready", res.status); const code = (raw as { error?: unknown } | null)?.error; return { ok: false, reason: reasonFor(res.status, raw), code: typeof code === "string" && /^[a-z_]{1,40}$/.test(code) ? code : `http_${res.status}` }; }
    try { return { ok: true, ...parseReceivingReady(res.status, raw, input.destination) }; }
    catch (e) { console.warn("[tsd receiving] rejected reply", e instanceof Error ? e.message : ""); return { ok: false, reason: "TSD Bridge sent details we couldn't verify. Don't send funds until it's confirmed.", code: "unverified" }; }
  } catch {
    return { ok: false, reason: "TSD Bridge didn't answer. Try again in a minute." };
  }
}
