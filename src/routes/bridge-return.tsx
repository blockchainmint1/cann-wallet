import { createFileRoute, Link } from "@tanstack/react-router";
import { useEffect, useState } from "react";
import { KYC_CHANNEL } from "@/lib/bridge/bridge-presentation";

// Bridge's pages return here. Terms: hand the agreement id to the wallet window
// on this exact origin, then close. Identity check: tell the wallet it finished
// (it re-reads the real status from Bridge itself) and close or go back.
export const Route = createFileRoute("/bridge-return")({
  head: () => ({ meta: [{ title: "Returning to your wallet — CannabisCoins" }, { name: "robots", content: "noindex" }] }),
  component: BridgeReturn,
});

function BridgeReturn() {
  const [mode, setMode] = useState<"terms" | "kyc" | null>(null);
  useEffect(() => {
    const q = new URLSearchParams(window.location.search);
    const id = q.get("signed_agreement_id");
    if (id && window.opener) {
      window.opener.postMessage({ type: "bridge-tos-accepted", agreementId: id }, window.location.origin);
      setMode("terms");
      setTimeout(() => window.close(), 400);
    } else if (q.has("kyc")) {
      setMode("kyc");
      if (typeof BroadcastChannel !== "undefined") {
        const ch = new BroadcastChannel(KYC_CHANNEL);
        ch.postMessage({ type: "bridge-kyc-done" });
        setTimeout(() => { ch.close(); window.close(); }, 600);
      }
    }
  }, []);
  return <main className="mx-auto max-w-md p-6 text-center">
    <h1 className="font-display text-2xl uppercase">{mode === "terms" ? "Thanks — terms accepted" : mode === "kyc" ? "Identity check sent" : "Bridge"}</h1>
    <p className="mt-2 text-muted-foreground">{mode === "kyc" ? "Taking you back to your wallet. If this window stays open, use the button below." : "You can close this window and return to your wallet."}</p>
    {mode !== "terms" && <Link to="/wallet" className="mt-6 inline-flex min-h-12 items-center justify-center rounded-full bg-primary px-6 font-medium text-primary-foreground">Back to my wallet</Link>}
  </main>;
}
