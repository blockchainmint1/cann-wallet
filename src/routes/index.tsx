import { useEffect } from "react";
import { createFileRoute, Link, useNavigate } from "@tanstack/react-router";
import { captureGiveLink } from "@/lib/give/favorites";
import { ArrowRight, Coins, KeyRound, MapPin, ScanLine, Store, Users, Wallet, Zap } from "lucide-react";
import { installedWalletLaunch } from "@/lib/installed-app-launch";
import { Button } from "@/components/ui/button";
import { BottomNav, BottomNavSpacer } from "@/components/bottom-nav";
import { useWallet } from "@/lib/wallet/wallet-context";
import hero from "@/assets/cannabis-hero.jpg.asset.json";
import { SiteFooter, SiteHeader } from "@/components/site-chrome";

let installedLaunchChecked = false;

export const Route = createFileRoute("/")({
  head: () => ({
    meta: [
      { title: "CannabisCoins Wallet — Cash that works for cannabis" },
      {
        name: "description",
        content:
          "The cannabis wallet for Texas Stable Dollar (TSD). Turn USDC into TSD or buy it from real people, then pay at the counter. Your keys stay on your phone.",
      },
      { property: "og:title", content: "CannabisCoins Wallet — Cash that works for cannabis" },
      {
        property: "og:description",
        content:
          "Get TSD in minutes and pay at the counter. A dollar that stays a dollar, in a wallet only you hold.",
      },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: Home,
});

function Home() {
  const { status } = useWallet();
  const navigate = useNavigate();

  // A "support this cause" link (/#churchname) opens the wallet, which asks before anything changes.
  useEffect(() => {
    if (captureGiveLink()) void navigate({ to: "/wallet" });
  }, [navigate]);

  useEffect(() => {
    if (installedLaunchChecked) return;
    installedLaunchChecked = true;
    const navigationEntry = window.performance.getEntriesByType("navigation")[0] as PerformanceNavigationTiming | undefined;
    const standalone = window.matchMedia("(display-mode: standalone)").matches ||
      window.matchMedia("(display-mode: fullscreen)").matches ||
      (window.navigator as Navigator & { standalone?: boolean }).standalone === true;
    const target = installedWalletLaunch(window.location.href, navigationEntry?.name, standalone);
    if (target) void navigate({ to: target, replace: true });
  }, [navigate]);

  const walletLabel = status === "locked" ? "Unlock wallet" : status === "none" ? "Set up wallet" : "Open wallet";
  return (
    <div className="min-h-screen bg-background text-foreground">
      <SiteHeader />

      <main>
        <section className="give-home-hero relative isolate flex items-end overflow-hidden">
          <img src={hero.url} alt="Cannabis plants under violet grow lights" width={1600} height={900} fetchPriority="high" className="absolute inset-0 -z-20 h-full w-full object-cover object-[70%_center]" />
          <div className="give-home-shade absolute inset-0 -z-10" />
          <div className="mx-auto w-full max-w-6xl px-5 pb-10 pt-24 sm:px-8 sm:pb-16">
            <p className="mb-4 inline-flex items-center gap-2 rounded-full border border-border bg-background/60 px-3 py-1 font-mono text-[11px] uppercase tracking-widest text-primary">
              <span aria-hidden className="h-1.5 w-1.5 rounded-full bg-primary" /> Dollar for dollar. On chain.
            </p>
            <h1 className="max-w-2xl font-display text-5xl font-semibold leading-[1.05] sm:text-7xl">
              Cash that works for <span className="leaf-text">cannabis.</span>
            </h1>
            <p className="mt-5 max-w-lg text-lg leading-relaxed text-foreground/85">
              CannabisCoins Wallet holds Texas Stable Dollar (TSD): a dollar you can spend at the counter without a card network deciding whether you may.
            </p>
            <div className="mt-7 flex flex-wrap gap-3">
              <Button asChild size="lg"><Link to="/get-tsd">Get TSD <ArrowRight /></Link></Button>
              <Button asChild size="lg" variant="outline" className="bg-background/50"><Link to="/wallet"><Wallet /> {walletLabel}</Link></Button>
            </div>
            <ul className="mt-7 flex flex-wrap gap-x-6 gap-y-2 text-sm text-foreground/85">
              <li className="flex items-center gap-2"><KeyRound className="h-4 w-4 text-primary" /> Your keys stay on your phone</li>
              <li className="flex items-center gap-2"><Coins className="h-4 w-4 text-primary" /> 1 USDC in, 1 TSD out</li>
              <li className="flex items-center gap-2"><Zap className="h-4 w-4 text-primary" /> No card networks</li>
            </ul>
          </div>
        </section>

        <section className="haze-bg">
          <div className="mx-auto max-w-6xl px-5 py-10 sm:px-8 sm:py-14">
            <p className="font-mono text-xs uppercase tracking-widest text-primary">Fill your wallet</p>
            <h2 className="mt-2 font-display text-3xl font-semibold sm:text-4xl">Two ways to get TSD.</h2>
            <div className="mt-6 grid gap-4 sm:grid-cols-2">
              <article className="flex flex-col rounded-2xl border border-border bg-card p-6">
                <span className="flex h-11 w-11 items-center justify-center rounded-full bg-primary/15 text-primary"><Coins className="h-5 w-5" /></span>
                <h3 className="mt-4 font-display text-2xl font-semibold">Send USDC</h3>
                <p className="mt-2 flex-1 text-sm leading-relaxed text-muted-foreground">Your wallet gets its own USDC address on Ethereum or Base. Send USDC there from any exchange or app and it lands as TSD.</p>
                <Button asChild variant="link" className="mt-4 justify-start px-0"><Link to="/get-tsd" hash="usdc">Get my USDC address <ArrowRight /></Link></Button>
              </article>
              <article className="flex flex-col rounded-2xl border border-border bg-card p-6">
                <span className="flex h-11 w-11 items-center justify-center rounded-full bg-accent/15 text-accent"><Users className="h-5 w-5" /></span>
                <h3 className="mt-4 font-display text-2xl font-semibold">Buy from a person</h3>
                <p className="mt-2 flex-1 text-sm leading-relaxed text-muted-foreground">See people selling TSD on the Seeds marketplace and pay them with Zelle, Venmo, Cash App, a bank transfer or cash.</p>
                <Button asChild variant="link" className="mt-4 justify-start px-0"><Link to="/get-tsd" hash="people">See TSD for sale <ArrowRight /></Link></Button>
              </article>
            </div>
          </div>
        </section>

        <section className="mx-auto max-w-6xl px-5 py-10 sm:px-8 sm:py-14">
          <p className="font-mono text-xs uppercase tracking-widest text-primary">How it works</p>
          <h2 className="mt-2 font-display text-3xl font-semibold sm:text-4xl">From zero to the counter.</h2>
          <ol className="mt-6 grid gap-4 sm:grid-cols-3">
            {[
              { icon: Wallet, title: "Set up your wallet", body: "Create a new seed phrase and a password. It takes about a minute and nobody else holds your keys." },
              { icon: Coins, title: "Get TSD", body: "Send USDC to your own address, or buy TSD from a seller on Seeds." },
              { icon: ScanLine, title: "Scan and pay", body: "Scan the store's code at the counter and approve the payment on your phone." },
            ].map((step, i) => (
              <li key={step.title} className="rounded-2xl border border-border bg-card p-6">
                <div className="flex items-center justify-between">
                  <step.icon className="h-6 w-6 text-primary" />
                  <span className="font-mono text-sm text-resin">0{i + 1}</span>
                </div>
                <h3 className="mt-4 text-xl font-semibold">{step.title}</h3>
                <p className="mt-2 text-sm leading-relaxed text-muted-foreground">{step.body}</p>
              </li>
            ))}
          </ol>
        </section>

        <section className="border-y border-border bg-card">
          <div className="mx-auto flex max-w-6xl flex-col gap-6 px-5 py-8 sm:flex-row sm:items-center sm:justify-between sm:px-8">
            <div className="flex items-start gap-4"><Store className="mt-1 h-7 w-7 shrink-0 text-primary" /><div><p className="font-mono text-xs uppercase tracking-widest text-primary">Where to spend</p><h2 className="mt-2 text-2xl font-semibold">Find stores that take TSD.</h2><p className="mt-2 text-sm text-muted-foreground">Browse the store list or the map, then pay by scanning at the counter.</p></div></div>
            <Button asChild size="lg" variant="outline" className="shrink-0"><Link to="/merchants"><MapPin /> Find stores</Link></Button>
          </div>
        </section>
        <section className="mx-auto max-w-6xl px-5 py-10 sm:px-8 sm:py-14">
          <p className="font-mono text-xs uppercase tracking-widest text-primary">Who it's for</p>
          <h2 className="mt-2 font-display text-3xl font-semibold sm:text-4xl">Both sides of the counter.</h2>
          <div className="mt-6 grid gap-4 sm:grid-cols-3">
            {([
              { to: "/shoppers", title: "Shoppers", body: "Pay at the counter without the ATM detour, and earn POP as you spend.", cta: "How shopping works" },
              { to: "/for-merchants", title: "Merchants", body: "Take TSD at the register: predictable cost, no chargebacks, less cash on site.", cta: "Accept TSD" },
              { to: "/about", title: "Our history", body: "From the original 2014 CannabisCoin to a wallet on a stable dollar.", cta: "Read the story" },
            ] as const).map((c) => (
              <article key={c.to} className="flex flex-col rounded-2xl border border-border bg-card p-6">
                <h3 className="font-display text-2xl font-semibold">{c.title}</h3>
                <p className="mt-2 flex-1 text-sm leading-relaxed text-muted-foreground">{c.body}</p>
                <Button asChild variant="link" className="mt-4 justify-start px-0"><Link to={c.to}>{c.cta} <ArrowRight /></Link></Button>
              </article>
            ))}
          </div>
        </section>
      </main>

      <SiteFooter />
      <BottomNavSpacer />
      <BottomNav />
    </div>
  );
}
