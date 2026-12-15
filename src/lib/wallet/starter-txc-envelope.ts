import { deriveTxcAddress } from "@/lib/wallet";
import { derivePrivateKey } from "@/lib/wallet/sign";
import { signTxcMessage } from "@/lib/wallet/txc-message";
import { STARTER_TXC_ACTION } from "@/lib/starter-txc";

/** A single-use request for starter TXC, signed by the main receiving-wallet key. */
export function starterTxcEnvelope(mnemonic: string) {
  const owner = deriveTxcAddress(mnemonic);
  const ts = Math.floor(Date.now() / 1000);
  const body = JSON.stringify({ to: owner, n: crypto.randomUUID() });
  const key = derivePrivateKey(mnemonic);
  try {
    const sig = signTxcMessage(key, `cp-card|${STARTER_TXC_ACTION}|${ts}|${body}`);
    return { owner, ts, action: STARTER_TXC_ACTION, body, sig };
  } finally { key.fill(0); }
}

const asked = new Set<string>();
const DONE_KEY = "cryptopop.starterTxc.done.v1";
/** Ask at most once per page visit, and not again on this device once the gift was sent. A hint only; the server decides. */
export function starterAlreadyAsked(address: string): boolean {
  if (asked.has(address)) return true;
  try { return localStorage.getItem(DONE_KEY) === address; } catch { return false; }
}
export function markStarterAsked(address: string, done = false): void {
  asked.add(address);
  if (done) { try { localStorage.setItem(DONE_KEY, address); } catch { /* storage unavailable */ } }
}
