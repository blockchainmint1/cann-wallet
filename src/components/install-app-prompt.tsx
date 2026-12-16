import { useEffect, useState } from "react";
import { Download, Share, X } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { isNative } from "@/lib/native/platform";
import { tryBrowserInstall, type BrowserInstallEvent } from "@/lib/home-screen-install";

const DISMISS_KEY = "cp-install-dismissed";
const MODAL_SHOWN_KEY = "cp-install-modal-shown";
let deferred: BrowserInstallEvent | null = null;
let listening = false;

function initInstallEvents() {
  if (listening) return;
  listening = true;
  window.addEventListener("beforeinstallprompt", (event) => {
    event.preventDefault();
    deferred = event as BrowserInstallEvent;
    window.dispatchEvent(new Event("cp-install-ready"));
  });
  window.addEventListener("appinstalled", () => {
    deferred = null;
    window.dispatchEvent(new Event("cp-install-ready"));
  });
}

function isStandalone() {
  return window.matchMedia("(display-mode: standalone)").matches ||
    window.matchMedia("(display-mode: fullscreen)").matches ||
    (navigator as Navigator & { standalone?: boolean }).standalone === true;
}

function platform(): "ios" | "android" | "other" {
  if (/iPhone|iPad|iPod/i.test(navigator.userAgent) || (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1)) return "ios";
  return /Android/i.test(navigator.userAgent) ? "android" : "other";
}

function useInstallation() {
  const [available, setAvailable] = useState(false);
  const [os, setOs] = useState<"ios" | "android" | "other">("other");
  const [show, setShow] = useState(false);
  const [busy, setBusy] = useState(false);
  useEffect(() => {
    initInstallEvents();
    setOs(platform());
    const update = () => setAvailable(!isNative() && !isStandalone());
    update();
    window.addEventListener("cp-install-ready", update);
    return () => window.removeEventListener("cp-install-ready", update);
  }, []);
  async function install() {
    if (busy) return;
    try { localStorage.setItem(MODAL_SHOWN_KEY, "1"); } catch { /* storage is optional */ }
    window.dispatchEvent(new Event("cp-install-opened"));
    setBusy(true);
    const event = deferred;
    deferred = null; // Browser install prompts are single-use, even if dismissed.
    const result = await tryBrowserInstall(event);
    if (result === "instructions") setShow(true);
    if (result === "accepted") setAvailable(false);
    setBusy(false);
  }
  return { available, os, show, setShow, busy, install };
}

function InstallInstructionsDialog({ os, onClose }: { os: "ios" | "android" | "other"; onClose: () => void }) {
  const embedded = window.self !== window.top;
  return (
    <Dialog open onOpenChange={(open) => { if (!open) onClose(); }}>
      <DialogContent className="max-w-[calc(100%_-_2rem)] rounded-lg bg-card sm:max-w-sm">
        <DialogHeader>
          <Download className="mb-2 h-7 w-7 text-primary" />
          <DialogTitle className="pr-5 font-display text-xl leading-snug">Install CannabisCoins</DialogTitle>
          <DialogDescription>Add CannabisCoins to your home screen.</DialogDescription>
        </DialogHeader>
        {embedded ? (
          <>
            <p className="text-sm text-muted-foreground">Open the wallet website in your phone’s browser to install it.</p>
            <Button asChild><a href="https://cannabiscoins.com" target="_blank" rel="noopener noreferrer">Open CannabisCoins</a></Button>
          </>
        ) : os === "ios" ? (
          <>
            <p className="text-sm leading-relaxed text-muted-foreground">In Safari, tap <Share className="inline h-4 w-4" /> <strong className="text-foreground">Share</strong>, then <strong className="text-foreground">Add to Home Screen</strong> and <strong className="text-foreground">Add</strong>. If you don’t see that option, open this website in Safari first.</p>
            <p className="rounded-xl border border-border bg-muted p-3 text-sm leading-relaxed text-muted-foreground"><strong className="text-foreground">Good to know on iPhone:</strong> the icon keeps its own copy of your wallet, separate from Safari. It’s easiest to add the icon first and set up your wallet inside it. Already have a wallet here? Open the icon and bring it in once: scan your Cold Storage Coin, type your 12 words, or restore your backup. It’s the same wallet and the same money.</p>
            <p className="text-xs leading-relaxed text-muted-foreground">On newer iPhones you can instead switch off <strong className="text-foreground">Open as Web App</strong> before tapping Add. The icon then opens in Safari, where your wallet already is, but without the full-screen app look.</p>
          </>
        ) : os === "android" ? (
          <p className="text-sm leading-relaxed text-muted-foreground">In Chrome, tap the <strong className="text-foreground">⋮ menu</strong>, then <strong className="text-foreground">Add to Home screen</strong> or <strong className="text-foreground">Install app</strong>, and confirm. If the option is missing, open this website directly in Chrome.</p>
        ) : (
          <p className="text-sm leading-relaxed text-muted-foreground">In Chrome or Edge, use the install icon beside the address bar or the browser menu’s <strong className="text-foreground">Install CannabisCoins</strong> option. On a phone, open this website in Safari or Chrome and choose <strong className="text-foreground">Add to Home Screen</strong>.</p>
        )}
        <Button variant="outline" onClick={onClose}>Got it</Button>
      </DialogContent>
    </Dialog>
  );
}

/** Shared action for the homepage, wallet and settings. */
export function InstallButton() {
  const i = useInstallation();
  if (!i.available) return null;
  return <>
    <Button variant="outline" size="sm" disabled={i.busy} onClick={() => void i.install()}><Download /> Install</Button>
    {i.show && <InstallInstructionsDialog os={i.os} onClose={() => i.setShow(false)} />}
  </>;
}

export function InstallInstructionsAutoPopup() {
  const i = useInstallation();
  useEffect(() => {
    if (!i.available || i.os !== "android" || deferred || window.self !== window.top) return;
    const timer = window.setTimeout(() => {
      if (deferred || isStandalone()) return;
      try {
        if (localStorage.getItem(MODAL_SHOWN_KEY)) return;
        localStorage.setItem(MODAL_SHOWN_KEY, "1");
      } catch { /* storage is optional */ }
      i.setShow(true);
    }, 1500);
    const cancelAutomatic = () => { window.clearTimeout(timer); i.setShow(false); };
    window.addEventListener("cp-install-opened", cancelAutomatic);
    return () => {
      window.clearTimeout(timer);
      window.removeEventListener("cp-install-opened", cancelAutomatic);
    };
  }, [i.available, i.os, i.setShow]);
  return i.show ? <InstallInstructionsDialog os={i.os} onClose={() => i.setShow(false)} /> : null;
}

export function InstallHintLine() {
  const i = useInstallation();
  if (!i.available || i.os === "other") return null;
  return <p className="mt-4 text-center text-xs text-muted-foreground">{i.os === "ios" ? <>In Safari, tap <Share className="inline h-3 w-3" /> Share, then Add to Home Screen.</> : <>In Chrome, open the ⋮ menu, then Add to Home screen or Install app.</>}</p>;
}

/** Setup screen, iPhone home-screen icon only: explains why a wallet made in Safari is not here. Text only. */
export function IphoneIconNote() {
  const [show, setShow] = useState(false);
  useEffect(() => { setShow(!isNative() && platform() === "ios" && isStandalone()); }, []);
  if (!show) return null;
  return <p role="note" className="mt-6 rounded-2xl border border-primary/30 bg-primary/10 p-4 text-sm leading-relaxed text-muted-foreground"><strong className="text-foreground">Already set up your wallet in Safari?</strong> On iPhone this icon keeps its own copy, so bring your wallet in once: scan your Cold Storage Coin, type your 12 words, or restore your backup. It’s the same wallet and the same money. Then choose a password for this icon.</p>;
}

/** Setup screen, iPhone Safari only: add the icon before making a wallet, so the wallet lives where it will be used. */
export function IphoneInstallFirstNote() {
  const i = useInstallation();
  if (!i.available || i.os !== "ios") return null;
  return <>
    {i.show && <InstallInstructionsDialog os={i.os} onClose={() => i.setShow(false)} />}
    <div role="note" className="mt-6 rounded-2xl border border-primary/30 bg-primary/10 p-4 text-sm leading-relaxed text-muted-foreground">
      <p><strong className="text-foreground">On iPhone, add the icon first.</strong> The home-screen icon keeps its own wallet, separate from Safari. Add CannabisCoins to your home screen, open it from the icon, and set up your wallet there so it stays put.</p>
      <Button size="sm" variant="outline" className="mt-3 w-full" disabled={i.busy} onClick={() => void i.install()}><Download /> Show me how</Button>
    </div>
  </>;
}

export function InstallAppPrompt({ dismissible = true }: { dismissible?: boolean }) {
  const i = useInstallation();
  const [dismissed, setDismissed] = useState(false);
  useEffect(() => {
    if (!dismissible) return;
    try { setDismissed(!!localStorage.getItem(DISMISS_KEY)); } catch { /* storage is optional */ }
  }, [dismissible]);
  if (!i.available || dismissed) return null;
  return <>
    {i.show && <InstallInstructionsDialog os={i.os} onClose={() => i.setShow(false)} />}
    <Card className="relative border-primary/30 bg-primary/10 p-4 text-sm">
      {dismissible && <Button variant="ghost" size="icon" aria-label="Hide install suggestion" className="absolute right-1 top-1" onClick={() => { try { localStorage.setItem(DISMISS_KEY, "1"); } catch { /* storage is optional */ } setDismissed(true); }}><X className="h-4 w-4" /></Button>}
      <p className="flex items-center gap-2 pr-8 font-display text-base"><Download className="h-4 w-4 text-primary" /> Put CannabisCoins on your home screen</p>
      <Button size="sm" variant="outline" className="mt-3 w-full" disabled={i.busy} onClick={() => void i.install()}><Download /> Install CannabisCoins</Button>
    </Card>
  </>;
}
