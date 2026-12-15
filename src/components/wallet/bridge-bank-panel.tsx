import { useCallback, useEffect, useRef, useState } from "react";
import { Copy, ExternalLink, Landmark, Loader2 } from "lucide-react";
import { toast } from "sonner";
import { useServerFn } from "@tanstack/react-start";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { useWallet } from "@/lib/wallet/wallet-context";
import { ownerEnvelope } from "@/lib/wallet/nfc-cards";
import { bridgeReceive, bridgeReceiveNonce, bridgeStart, bridgeStatus, bridgeTosLink } from "@/lib/bridge/bridge.functions";
import { receivingIssuedAt, receivingMessage, registeredForWallet } from "@/lib/bridge/tsd-receiving";
import { derivePrivateKey } from "@/lib/wallet/sign";
import { signTxcMessage, verifyTxcMessage } from "@/lib/wallet/txc-message";
import { canShowBankInstructions, KYC_CHANNEL, offerOneTap, offerRecheck } from "@/lib/bridge/bridge-presentation";

const kycReturnUrl = () => `${window.location.origin}/bridge-return?kyc=1`;

type Status = Awaited<ReturnType<typeof bridgeStatus>>;

/** Bank (ACH/wire) top-up through Bridge. Dollars become USDC sent to this
 *  wallet's own TSD deposit address, then TSD mints into the wallet. */
export function BridgeBankPanel({ depositAddress, rail, onConnect, connecting = false }: {
  depositAddress: string | null; rail: "base" | "ethereum" | null;
  onConnect?: () => void; connecting?: boolean;
}) {
  const { mnemonic, address } = useWallet();
  const tos = useServerFn(bridgeTosLink), start = useServerFn(bridgeStart), status = useServerFn(bridgeStatus);
  const receiveNonce = useServerFn(bridgeReceiveNonce), receive = useServerFn(bridgeReceive);
  const [autoNote, setAutoNote] = useState<string | null>(null);
  const [recheck, setRecheck] = useState<"ok" | "failed" | null>(null);
  const [st, setSt] = useState<Status | null>(null);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState<string | null>(null);
  const [agreementId, setAgreementId] = useState<string | null>(null);
  const [form, setForm] = useState({ firstName: "", lastName: "", email: "" });
  const popup = useRef<Window | null>(null);
  const kycWin = useRef<Window | null>(null);

  const refresh = useCallback(async () => {
    if (!mnemonic) return;
    setBusy(true); setErr(null);
    try { setSt(await status({ data: ownerEnvelope(mnemonic, "bridge-status", { depositAddress, rail, returnUrl: kycReturnUrl() }) })); }
    catch (e) { setErr(e instanceof Error ? e.message : "Couldn't reach Bridge"); }
    finally { setBusy(false); }
  }, [mnemonic, depositAddress, rail, status]);

  useEffect(() => { void refresh(); }, [refresh]);

  useEffect(() => {
    const onMsg = (e: MessageEvent) => {
      if (e.origin !== window.location.origin || e.source !== popup.current) return;
      const d = e.data as { type?: string; agreementId?: unknown };
      if (d?.type === "bridge-tos-accepted" && typeof d.agreementId === "string" && /^[0-9a-f-]{36}$/i.test(d.agreementId)) setAgreementId(d.agreementId);
    };
    window.addEventListener("message", onMsg);
    return () => window.removeEventListener("message", onMsg);
  }, []);

  // Identity check finished in the other window: close it and move on.
  useEffect(() => {
    if (typeof BroadcastChannel === "undefined") return;
    const ch = new BroadcastChannel(KYC_CHANNEL);
    ch.onmessage = (e) => {
      if ((e.data as { type?: string } | null)?.type !== "bridge-kyc-done") return;
      try { kycWin.current?.close(); } catch { /* already closed */ }
      kycWin.current = null;
      void refresh();
    };
    return () => ch.close();
  }, [refresh]);

  /** Open inside the tap (phones block later popups) and cut the link back to
   *  this wallet page so the identity site can never steer it. */
  function openKycWindow(): Window | null {
    const w = window.open("about:blank", "bridge-kyc");
    if (w) { try { w.opener = null; } catch { /* ignore */ } }
    kycWin.current = w;
    return w;
  }

  function continueKyc(url: string) {
    const w = openKycWindow();
    // Never send this wallet page away: that would lock the wallet.
    if (w) w.location.href = url; else setErr("Your browser blocked the identity window. Allow pop-ups for this site, then tap again.");
  }

  async function openTerms() {
    if (!mnemonic) return;
    const w = window.open("about:blank", "bridge-tos", "width=480,height=760");
    popup.current = w;
    setBusy(true); setErr(null);
    try {
      const r = await tos({ data: ownerEnvelope(mnemonic, "bridge-tos", { returnUrl: `${window.location.origin}/bridge-return` }) });
      if (w) w.location.href = r.url; else window.open(r.url, "bridge-tos");
    } catch (e) { w?.close(); setErr(e instanceof Error ? e.message : "Couldn't open Bridge"); }
    finally { setBusy(false); }
  }

  async function submit() {
    if (!mnemonic || !agreementId) return;
    const w = openKycWindow();
    setBusy(true); setErr(null);
    try {
      const r = await start({ data: ownerEnvelope(mnemonic, "bridge-start", { ...form, agreementId, returnUrl: kycReturnUrl() }) });
      if (w) w.location.href = r.kycUrl;
      await refresh();
    } catch (e) { w?.close(); setErr(e instanceof Error ? e.message : "Couldn't start verification"); setBusy(false); }
  }

  /** One tap: this wallet approves its own address for receiving only, on this
   *  device, and the server sets up bank details from TSD's validated reply. */
  async function autoReceive() {
    if (!mnemonic || !address) return;
    const bound = offerRecheck(st, address);
    setBusy(true); setErr(null); setAutoNote(null); setRecheck(null);
    let key: Uint8Array | null = null;
    try {
      const n = await receiveNonce({ data: ownerEnvelope(mnemonic, "bridge-receive-nonce", {}) });
      if (!("nonce" in n)) { setAutoNote(n.reason); return; }
      const issuedAt = receivingIssuedAt(n.now);
      const message = receivingMessage(address, n.nonce, issuedAt);
      key = derivePrivateKey(mnemonic);
      const signature = signTxcMessage(key, message);
      if (!verifyTxcMessage(address, message, signature)) throw new Error("This wallet couldn't approve its own receiving address.");
      const r = await receive({ data: ownerEnvelope(mnemonic, "bridge-receive", { destination: address, nonce: n.nonce, issuedAt, signature }) });
      if (r.stage === "ready") { setSt(r); if (bound) setRecheck("ok"); }
      else { setAutoNote(r.reason); if (bound) setRecheck("failed"); }
    } catch (e) { if (bound) setRecheck("failed"); setErr(e instanceof Error ? e.message : "Couldn't set up delivery"); }
    finally { key?.fill(0); setBusy(false); }
  }

  const copy = (v: string, label: string) => { void navigator.clipboard.writeText(v); toast.success(`${label} copied`); };

  const bankDetailsOk = st?.stage === "ready" && !st.destinationChanged && (canShowBankInstructions(depositAddress, rail, st.destination, st.rail, st.destinationChanged) || registeredForWallet(st.receivingDestination, address));
  const checkFailed = recheck === "failed" || (st?.stage === "ready" && st.deliveryCheckFailed && recheck !== "ok");
  const showInstructions = bankDetailsOk && !checkFailed;
  const canRecheck = offerRecheck(st, address);
  const auto = offerOneTap(st ?? null, Boolean(showInstructions));
  const needsConnection = st?.stage === "needs-tsd" || (st?.stage === "ready" && !showInstructions && !canRecheck);

  return <section className="space-y-3">
    <div className="flex items-center gap-2"><Landmark className="h-5 w-5 shrink-0 text-primary" /><h3 className="font-display text-lg uppercase">Pay from your bank</h3></div>
    <p className="text-muted-foreground">Bank transfer through Bridge, our licensed partner. Dollars turn into TSD in this wallet. CannabisCoins never holds your money or your ID.</p>
    {err && <p role="alert" className="rounded-lg border border-destructive/50 bg-destructive/10 p-3 text-destructive">{err}</p>}
    {!st && busy && <Loader2 className="h-5 w-5 animate-spin" />}

    {st?.stage === "new" && !st.allowed && <div role="status" className="space-y-2 rounded-lg border border-border bg-muted p-3">
      <p>Bridge Topup is open to approved wallets only for now. To be added, share this wallet code with CannabisCoins:</p>
      <p className="break-all font-mono text-xs">{st.pilotCode}</p>
      <Button variant="outline" className="w-full rounded-full" onClick={() => copy(st.pilotCode, "Wallet code")}><Copy className="mr-2 h-4 w-4" />Copy wallet code</Button>
    </div>}
    {st?.stage === "new" && st.allowed && !agreementId && <Button className="h-12 w-full rounded-full" disabled={busy} onClick={openTerms}>Step 1 · Accept Bridge's terms <ExternalLink className="ml-2 h-4 w-4" /></Button>}
    {st?.stage === "new" && st.allowed && agreementId && <div className="space-y-3">
      <p>Step 2 · Your legal name and email, as on your ID. Bridge checks your identity on its own secure page next.</p>
      <div className="grid grid-cols-2 gap-2">
        <div><Label htmlFor="b-first">First name</Label><Input id="b-first" autoComplete="given-name" value={form.firstName} onChange={e => setForm({ ...form, firstName: e.target.value })} /></div>
        <div><Label htmlFor="b-last">Last name</Label><Input id="b-last" autoComplete="family-name" value={form.lastName} onChange={e => setForm({ ...form, lastName: e.target.value })} /></div>
      </div>
      <div><Label htmlFor="b-email">Email</Label><Input id="b-email" type="email" autoComplete="email" value={form.email} onChange={e => setForm({ ...form, email: e.target.value })} /></div>
      <Button className="h-12 w-full rounded-full" disabled={busy || !form.firstName || !form.lastName || !form.email} onClick={submit}>Verify my identity with Bridge</Button>
    </div>}

    {st?.stage === "verifying" && <div className="space-y-2">
      <p role="status">{st.status === "bank_transfers_awaiting_approval" ? "Your identity is verified. Bridge is still approving bank transfers for your account — check again shortly." : `Bridge is checking your identity (${st.status.replace(/_/g, " ")}). This usually takes a minute or two.`}</p>
      {st.kycUrl && <Button variant="outline" className="w-full rounded-full" onClick={() => { if (st.kycUrl) continueKyc(st.kycUrl); }}>Continue identity check <ExternalLink className="ml-2 h-4 w-4" /></Button>}
      <Button variant="ghost" className="w-full rounded-full" disabled={busy} onClick={refresh}>Check again</Button>
    </div>}
    {st?.stage === "blocked" && <p role="status" className="rounded-lg border border-border bg-muted p-3">Bridge can't open bank top-ups for this account right now ({st.status}). Please contact Bridge support.</p>}
    {needsConnection && <div className="space-y-3">
      <p role="status">{auto ? "You're verified. One tap and your bank details are ready." : "Bridge verification is complete. Connect your TSD receiving account to finish bank top-up setup."}</p>
      <p className="text-muted-foreground">Bridge sends USDC. TSD converts it and delivers Texas Stable Dollars to this wallet.</p>
      {auto && <>
        <p className="break-all text-xs text-muted-foreground">TSD will be delivered to this wallet: <span className="font-mono">{address}</span>. This approves receiving only — nothing can be spent.</p>
        <Button className="min-h-12 w-full rounded-full" disabled={busy} onClick={autoReceive}>{busy ? "Setting up…" : autoNote ? "Try again" : "Get my bank details"}</Button>
      </>}
      {autoNote && <p role="status" className="rounded-lg border border-border bg-muted p-3">{autoNote}</p>}
      {!auto && onConnect && <Button variant="outline" className="min-h-12 w-full rounded-full" disabled={connecting || busy} onClick={onConnect}>{connecting ? "Waiting for receiving approval…" : "Connect TSD receiving account"}</Button>}
    </div>}
    {!st && !busy && err && <Button variant="outline" className="w-full rounded-full" onClick={refresh}>Try again</Button>}

    {st?.stage === "ready" && <div className="space-y-3">
      {st.destinationChanged && <p role="alert" className="rounded-lg border border-destructive/50 bg-destructive/10 p-3 text-destructive">Your TSD deposit address changed since these bank details were made. Don't send money until this is fixed — contact support.</p>}
      {showInstructions && st.instructions ? <>
        <p>Send a bank transfer ({st.instructions.rails.map(r => r.replace("_push", "").toUpperCase()).join(", ") || "ACH or wire"}) from a US account in <strong>your own name</strong> to:</p>
        <dl className="space-y-2">
          {([["Bank", st.instructions.bankName], ["Routing number", st.instructions.routingNumber], ["Account number", st.instructions.accountNumber], ["Beneficiary", st.instructions.beneficiaryName], ["Bank address", st.instructions.bankAddress]] as const).filter(([, v]) => v).map(([k, v]) =>
            <div key={k} className="grid grid-cols-[minmax(0,1fr)_auto] items-center gap-2 rounded-lg bg-muted p-2">
              <div className="min-w-0"><dt className="text-xs text-muted-foreground">{k}</dt><dd className="break-all font-mono text-sm">{v}</dd></div>
              <Button size="icon" variant="ghost" className="shrink-0" aria-label={`Copy ${k}`} onClick={() => copy(v, k)}><Copy className="h-4 w-4" /></Button>
            </div>)}
        </dl>
        {st.limits && <p className="text-xs text-muted-foreground">Minimum ${st.limits.minUsd} · Maximum ${st.limits.maxUsd} · TSD conversion fee {st.limits.feeBps / 100}%</p>}
        <p className="text-xs text-muted-foreground">These details are yours to reuse. ACH usually lands in 1–3 business days; TSD then appears here.</p>
      </> : showInstructions ? <p role="status">Bridge is preparing your bank details. Check again shortly.</p> : null}
      {canRecheck && <>
        {recheck === "ok" && <p role="status" className="rounded-lg border border-border bg-muted p-3">Checked with TSD just now: your bank details still deliver to this wallet.</p>}
        {checkFailed && <p role="alert" className="rounded-lg border border-destructive/50 bg-destructive/10 p-3 text-destructive">{autoNote ?? (recheck === "failed" ? "We couldn't confirm delivery with TSD." : "The last delivery check with TSD didn't match your saved bank details. Don't send money.")} Your bank details are hidden until this check passes.</p>}
        <Button variant="ghost" className="min-h-11 w-full rounded-full" disabled={busy} onClick={autoReceive}>{busy ? "Checking…" : "Re-check delivery"}</Button>
      </>}
    </div>}
  </section>;
}
