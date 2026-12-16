import { sha256 } from "@noble/hashes/sha256";
import { hex } from "@scure/base";
// Bridge (bridge.xyz) onramp: bank dollars -> USDC delivered to the wallet's own
// tsd.honest.money deposit address, where TSD mints into the wallet. CannabisCoins
// never holds funds; Bridge holds identity data, we store only ids.
const API = "https://api.bridge.xyz/v0";

function key(): string {
  const k = process.env.bridge_api;
  if (!k) throw new Error("Bank top-ups are not configured");
  return k;
}

export async function bridge<T>(path: string, init: { method?: string; body?: unknown; idem?: string } = {}): Promise<T> {
  const headers: Record<string, string> = { "Api-Key": key(), Accept: "application/json" };
  if (init.body !== undefined) headers["Content-Type"] = "application/json";
  // The key follows the request body, so a corrected retry is a new request
  // while an identical retry is still safely de-duplicated.
  if (init.method === "POST") headers["Idempotency-Key"] = init.idem ? await idemKey(init.idem, init.body) : crypto.randomUUID();
  const res = await fetch(`${API}${path}`, {
    method: init.method ?? "GET", headers,
    body: init.body === undefined ? undefined : JSON.stringify(init.body),
    signal: AbortSignal.timeout(15_000),
  });
  const text = await res.text();
  if (!res.ok) {
    console.error(`[bridge] ${init.method ?? "GET"} ${path.replace(/\/[^/]*$/, "/…")} ${res.status}`);
    throw new Error("Bridge couldn't complete that step — please try again");
  }
  return (text ? JSON.parse(text) : {}) as T;
}

export type DepositInstructions = {
  bankName: string; accountNumber: string; routingNumber: string;
  beneficiaryName: string; beneficiaryAddress: string; bankAddress: string; rails: string[];
};

export function toInstructions(i: Record<string, unknown> | undefined): DepositInstructions | null {
  if (!i) return null;
  const s = (k: string) => (typeof i[k] === "string" ? (i[k] as string) : "");
  if (!s("bank_account_number") || !s("bank_routing_number")) return null;
  return {
    bankName: s("bank_name"), accountNumber: s("bank_account_number"), routingNumber: s("bank_routing_number"),
    beneficiaryName: s("bank_beneficiary_name"), beneficiaryAddress: s("bank_beneficiary_address"),
    bankAddress: s("bank_address"),
    rails: Array.isArray(i.payment_rails) ? (i.payment_rails as unknown[]).filter((x): x is string => typeof x === "string") : [],
  };
}

// Our own addresses only. Any other *.lovable.app site is someone else's.
const RETURN_ORIGINS = [
  "https://cannabiscoins.com", "https://pop-perks-passport.lovable.app",
  "https://id-preview--1bbff9b0-9fcd-4b46-8211-734c1738bc17.lovable.app", "http://localhost:8080",
];

/** Only our own /bridge-return page may be used as a return address. */
export function allowedReturnUrl(returnUrl: string): string {
  const u = new URL(returnUrl);
  if (!RETURN_ORIGINS.includes(u.origin) || u.pathname !== "/bridge-return") throw new Error("Unexpected return page");
  return u.toString();
}

/** True only for bridge.xyz itself or one of its subdomains, over https. */
export function isBridgeHost(u: URL): boolean {
  return u.protocol === "https:" && (u.hostname === "bridge.xyz" || u.hostname.endsWith(".bridge.xyz"));
}

/** Bridge's identity link is used exactly as returned; the host check is a defence only. */
export function checkedKycLink(kycUrl: string): string {
  const u = new URL(kycUrl);
  if (!(isBridgeHost(u) || (u.protocol === "https:" && u.hostname === "bridge.withpersona.com"))) throw new Error("Unexpected Bridge link");
  return kycUrl;
}

/** Path that asks Bridge for an identity link which returns to our own page. */
export function kycLinkPath(customerId: string, returnUrl: string | undefined): string {
  const q = returnUrl ? `?redirect_uri=${encodeURIComponent(allowedReturnUrl(returnUrl))}` : "";
  return `/customers/${encodeURIComponent(customerId)}/kyc_link${q}`;
}

export async function idemKey(prefix: string, body: unknown): Promise<string> {
  const d = new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(JSON.stringify(body ?? null))));
  return `${prefix}-${Array.from(d.slice(0, 12), (b) => b.toString(16).padStart(2, "0")).join("")}`;
}

/** Bank pay-in needs more than a verified identity: the customer must not be
 *  restricted and Bridge must have approved its "base" (US dollar) endorsement. */
export type CustomerGate = "blocked" | "verifying" | "ready";
export function customerGate(c: { status?: unknown; endorsements?: unknown }): CustomerGate {
  const status = typeof c.status === "string" ? c.status : "";
  if (["rejected", "offboarded", "paused", "deposits_restricted"].includes(status)) return "blocked";
  if (status !== "active") return "verifying";
  const base = Array.isArray(c.endorsements)
    ? (c.endorsements as unknown[]).find((e) => (e as { name?: unknown } | null)?.name === "base") as { status?: unknown } | undefined
    : undefined;
  return base?.status === "approved" ? "ready" : "verifying";
}

/** Pilot: only approved wallets (or ones already signed up) may start with Bridge. */
export const BRIDGE_PILOT_ONLY = true;
/** Ceiling on brand-new Bridge sign-ups across all wallets in any 24 hours. */
export const DAILY_NEW_CUSTOMER_CAP = 25;
export function underDailyCap(createdLast24h: number | null): boolean {
  return createdLast24h !== null && createdLast24h < DAILY_NEW_CUSTOMER_CAP;
}

type Env = { owner: string; ts: number; action: string; body: string; sig: string };
/** What "used" means for a signed request: the request itself (who, what, when, body),
 *  never the signature text, which has more than one valid spelling. */
export function envelopeKey(e: Pick<Env, "owner" | "ts" | "action" | "body">): string {
  return `env1:${hex.encode(sha256(new TextEncoder().encode(JSON.stringify([e.owner, e.action, e.ts, e.body]))))}`;
}
/** Verify the owner's signed request and burn it: each one works exactly once. */
export async function openEnvelope(data: Env, action: string) {
  const s = await import("@/lib/nfc-card.server");
  s.verifyOwner(data, action);
  const sb = await s.admin();
  const { error } = await sb.from("bridge_used_envelopes").insert({ sig: envelopeKey(data) });
  if (error) throw new Error(error.code === "23505" ? "That request was already used. Please try again." : "Couldn't check that request. Please try again.");
  if (Math.random() < 0.05) await sb.from("bridge_used_envelopes").delete().lt("used_at", new Date(Date.now() - 15 * 60_000).toISOString());
  return sb;
}

export async function pilotAllowed(sb: Awaited<ReturnType<typeof openEnvelope>>, owner: string, hasCustomer: boolean): Promise<boolean> {
  if (!BRIDGE_PILOT_ONLY || hasCustomer) return true;
  const { data } = await sb.from("bridge_pilot_wallets").select("owner_address").eq("owner_address", owner).maybeSingle();
  return Boolean(data);
}

/** While true, only listed wallets may set up a USDC address. Turning it off
 *  opens setup to every wallet, still under the daily new-wallet ceiling. */
export const USDC_PILOT_ONLY = false;
/** Unlike Bridge sign-up, an existing customer is not an exception to the list. */
export async function usdcDepositAllowed(sb: Awaited<ReturnType<typeof openEnvelope>>, owner: string, pilotOnly: boolean = USDC_PILOT_ONLY): Promise<boolean> {
  return pilotOnly ? pilotAllowed(sb, owner, false) : true;
}

/** The popup route may create bank details only while one-tap delivery is not configured. */
export const popupMayCreate = (auto: boolean, depositAddress: string | null, rail: string | null) =>
  !auto && Boolean(depositAddress && rail);

export const WALLET_TAKEN = "That wallet already receives for another account.";
type ClaimDb = Pick<Awaited<ReturnType<typeof openEnvelope>>, "from">;
/** Bind a receiving wallet to this owner's Bridge identity before any bank
 *  account is made. The database allows each wallet one identity only. */
export async function claimReceivingWallet(sb: ClaimDb, owner: string, destination: string): Promise<string | null> {
  const { error } = await sb.from("bridge_customers").update({ receiving_destination: destination, updated_at: new Date().toISOString() }).eq("owner_address", owner);
  if (!error) return null;
  return error.code === "23505" ? WALLET_TAKEN : "Couldn't save your receiving wallet. Try again.";
}

/** TSD's fresh answer still matches the saved bank details: same landing address, saved network still offered. */
export function sameDelivery(depositAddress: string, rails: readonly string[], savedAddress: string | null, savedRail: string | null): boolean {
  return Boolean(savedAddress) && depositAddress.toLowerCase() === (savedAddress ?? "").toLowerCase() &&
    (savedRail === "base" || savedRail === "ethereum") && rails.includes(savedRail);
}
/** Saved bank details may be handed out only while no failed delivery check is on record. */
export const mayReadBankDetails = (destinationChanged: boolean, deliveryCheckFailedAt: string | null | undefined) =>
  !destinationChanged && !deliveryCheckFailedAt;
