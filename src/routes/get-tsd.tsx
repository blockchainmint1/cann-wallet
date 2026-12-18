import { useEffect, useState } from "react";
import { createFileRoute, Link } from "@tanstack/react-router";
import { useServerFn } from "@tanstack/react-start";
import { useQuery } from "@tanstack/react-query";
import { ArrowRight, Coins, ExternalLink, Loader2, ShieldCheck, Users, Wallet } from "lucide-react";
import { Button } from "@/components/ui/button";
import { BottomNav, BottomNavSpacer } from "@/components/bottom-nav";
import { SiteFooter, SiteHeader } from "@/components/site-chrome";
import { TopUpSheet } from "@/components/wallet/topup-sheet";
import { useWallet } from "@/lib/wallet/wallet-context";
import { listSeedsTsdOffers } from "@/lib/seeds-offers.functions";
import { type SeedsOffer } from "@/lib/seeds-offers";
import { seedsBuyUrl } from "@/lib/seeds-buy-link";

const title = "Get TSD — CannabisCoins Wallet";
const description =
  "Two ways to fill your CannabisCoins Wallet: convert USDC into TSD, or buy TSD from a person on the Seeds marketplace.";

export const Route = createFileRoute("/get-tsd")({
  head: () => ({
    meta: [
      { title },
      { name: "description", content: description },
      { property: "og:title", content: title },
      { property: "og:description", content: description },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary" },
    ],
  }),
  component: GetTsd,
});

const money = (n: number) => n.toLocaleString("en-US", { style: "currency", currency: "USD", maximumFractionDigits: n % 1 ? 2 : 0 });

function GetTsd() {
  const { status, address } = useWallet();
  const [topUpOpen, setTopUpOpen] = useState(false);

  // The address arrives after the page: scroll to the linked section once.
  useEffect(() => {
    const id = window.location.hash.slice(1);
    if (id === "usdc" || id === "people") document.getElementById(id)?.scrollIntoView();
  }, []);

  return (
    <div className="min-h-screen bg-background text-foreground">
      <SiteHeader />
      <main className="haze-bg">
        <div className="mx-auto max-w-3xl px-5 py-8 sm:px-8 sm:py-12">
          <p className="font-mono text-xs uppercase tracking-widest text-primary">Fill your wallet</p>
          <h1 className="mt-2 font-display text-4xl font-semibold sm:text-5xl">Get TSD</h1>
          <p className="mt-3 max-w-xl text-muted-foreground">
            Texas Stable Dollar is the dollar your wallet spends. Pick the way that suits you.
          </p>

          <section id="people" aria-labelledby="people-title" className="mt-8 scroll-mt-6 rounded-2xl border border-border bg-card p-6">
            <div className="flex items-start gap-4">
              <span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-full bg-accent/15 text-accent"><Users className="h-5 w-5" /></span>
              <div className="min-w-0">
                <h2 id="people-title" className="font-display text-2xl font-semibold">Buy TSD from a person</h2>
                <p className="mt-2 text-sm leading-relaxed text-muted-foreground">
                  Sellers on the Seeds marketplace take Zelle, Venmo, Cash App, bank transfers or cash. The trade itself happens on Seeds, which is part of the honest.money ecosystem.
                </p>
              </div>
            </div>
            <SeedsDestination status={status} address={address} />
            <SeedsSellers receiveAddress={status === "unlocked" ? address : null} />
            <p className="mt-4 flex items-start gap-2 text-xs text-muted-foreground">
              <ShieldCheck className="mt-0.5 h-4 w-4 shrink-0 text-primary" />
              Only pay a seller inside the Seeds trade room. CannabisCoins Wallet never asks you to pay anyone.
            </p>
          </section>

          <section id="usdc" aria-labelledby="usdc-title" className="mt-5 scroll-mt-6 rounded-2xl border border-border bg-card p-6">
            <div className="flex items-start gap-4">
              <span className="flex h-11 w-11 shrink-0 items-center justify-center rounded-full bg-primary/15 text-primary"><Coins className="h-5 w-5" /></span>
              <div className="min-w-0">
                <h2 id="usdc-title" className="font-display text-2xl font-semibold">Convert USDC to TSD</h2>
                <p className="mt-2 text-sm leading-relaxed text-muted-foreground">
                  Your wallet gets one USDC address of its own, on Ethereum or Base. Anything you send there arrives in this wallet as TSD. The amounts allowed and any fee are shown with the address.
                </p>
              </div>
            </div>
            <div className="mt-5">
              {status === "loading" ? (
                <p className="flex items-center gap-2 text-sm text-muted-foreground"><Loader2 className="h-4 w-4 animate-spin" /> Checking your wallet…</p>
              ) : status === "unlocked" && address ? (
                <Button size="lg" className="w-full sm:w-auto" onClick={() => setTopUpOpen(true)}>Show my USDC address <ArrowRight /></Button>
              ) : (
                <div className="space-y-2">
                  <Button asChild size="lg" className="w-full sm:w-auto">
                    <Link to="/wallet">{status === "locked" ? "Unlock wallet" : "Set up wallet"} <ArrowRight /></Link>
                  </Button>
                  <p className="text-xs text-muted-foreground">
                    {status === "locked"
                      ? "Unlock your wallet, then tap Top up to see your address."
                      : "Create your wallet first. Then tap Top up to see your address."}
                  </p>
                </div>
              )}
            </div>
          </section>
        </div>
      </main>
      <SiteFooter />
      <BottomNavSpacer />
      <BottomNav />
      <TopUpSheet open={topUpOpen} onOpenChange={setTopUpOpen} address={address} side="buy" />
    </div>
  );
}

type WalletStatus = ReturnType<typeof useWallet>["status"];

/** Says, before anything is tapped, which address Seeds will be given. */
function SeedsDestination({ status, address }: { status: WalletStatus; address: string | null }) {
  if (status === "loading") return null;
  if (status === "unlocked" && address) {
    return (
      <div className="mt-5 rounded-xl border border-primary/40 bg-primary/10 p-4">
        <p className="font-mono text-[11px] uppercase tracking-widest text-primary">Your TSD address</p>
        <p data-testid="seeds-receive-address" className="mt-1 break-all font-mono text-sm">{address}</p>
        <p className="mt-2 text-xs leading-relaxed text-muted-foreground">
          Tapping a Seeds button below shares this address with Seeds, so the seller's TSD can come straight to this wallet. Before you pay, check that the Seeds trade page shows "Coins go to" this same address.
        </p>
      </div>
    );
  }
  return (
    <div className="mt-5 space-y-3 rounded-xl border border-border bg-muted p-4">
      <p className="text-sm">
        {status === "locked" ? "Unlock your wallet" : "Set up your wallet"} first, so Seeds knows where to send your TSD.
      </p>
      <Button asChild className="h-11 w-full sm:w-auto">
        <Link to="/wallet"><Wallet /> {status === "locked" ? "Unlock wallet" : "Set up wallet"}</Link>
      </Button>
    </div>
  );
}

function SeedsSellers({ receiveAddress }: { receiveAddress: string | null }) {
  const fetchOffers = useServerFn(listSeedsTsdOffers);
  const offers = useQuery({ queryKey: ["seeds-tsd-offers"], queryFn: () => fetchOffers(), staleTime: 60_000 });

  const openSeeds = (
    <Button asChild variant="outline" className="w-full sm:w-auto">
      <a href={seedsBuyUrl({ receiveAddress })} target="_blank" rel="noopener noreferrer">Open the Seeds marketplace <ExternalLink /></a>
    </Button>
  );

  if (offers.isPending) {
    return <p className="mt-5 flex items-center gap-2 text-sm text-muted-foreground"><Loader2 className="h-4 w-4 animate-spin" /> Looking for sellers…</p>;
  }
  if (offers.isError || offers.data.status === "unavailable") {
    return (
      <div className="mt-5 space-y-3">
        <p className="rounded-xl border border-border bg-muted p-3 text-sm">The live seller list can't be shown here right now. You can still see who is selling TSD on Seeds.</p>
        <div className="flex flex-wrap gap-2">
          <Button onClick={() => void offers.refetch()} disabled={offers.isFetching} className="w-full sm:w-auto">
            {offers.isFetching ? <Loader2 className="animate-spin" /> : null} Try again
          </Button>
          {openSeeds}
        </div>
      </div>
    );
  }
  if (offers.data.offers.length === 0) {
    return (
      <div className="mt-5 space-y-3">
        <p className="rounded-xl border border-border bg-muted p-3 text-sm">Nobody is selling TSD on Seeds at the moment. Check back soon, or convert USDC instead.</p>
        {openSeeds}
      </div>
    );
  }
  return (
    <div className="mt-5 space-y-3">
      <ul className="space-y-3">
        {offers.data.offers.map((o) => <SellerRow key={o.id} offer={o} receiveAddress={receiveAddress} />)}
      </ul>
      {openSeeds}
    </div>
  );
}

function SellerRow({ offer, receiveAddress }: { offer: SeedsOffer; receiveAddress: string | null }) {
  return (
    <li className="rounded-xl border border-border bg-background/60 p-4">
      <div className="grid grid-cols-[minmax(0,1fr)_auto] items-start gap-3">
        <div className="min-w-0">
          <p className="truncate font-semibold">{offer.seller.handle}</p>
          <p className="mt-0.5 font-mono text-[11px] uppercase tracking-widest text-muted-foreground">
            <span className={offer.seller.online ? "text-primary" : undefined}>{offer.seller.online ? "Online" : "Offline"}</span>
            {" · "}{offer.seller.trades} trades · score {Math.round(offer.seller.score)}
          </p>
        </div>
        <p className="shrink-0 text-right font-mono text-lg">
          {money(offer.price)} <span className="text-xs text-muted-foreground">/ TSD</span>
        </p>
      </div>
      <p className="mt-2 text-sm text-muted-foreground">
        {money(offer.minFiat)} to {money(offer.maxFiat)}{offer.feePct > 0 ? ` · ${offer.feePct}% fee` : ""}{offer.methods.length ? ` · ${offer.methods.join(", ")}` : ""}
      </p>
      {receiveAddress ? (
        <Button asChild className="mt-3 h-11 w-full sm:w-auto">
          <a href={seedsBuyUrl({ offerId: offer.id, receiveAddress })} target="_blank" rel="noopener noreferrer">Buy on Seeds <ExternalLink /></a>
        </Button>
      ) : null}
    </li>
  );
}
