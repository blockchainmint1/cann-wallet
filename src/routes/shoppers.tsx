import { createFileRoute, Link } from "@tanstack/react-router";
import { ArrowRight, Gift, Lock, MapPin, Wallet } from "lucide-react";
import { Button } from "@/components/ui/button";
import { FeatureGrid, StepList, StoryPage } from "@/components/story-page";

const title = "Spend TSD at dispensaries — CannabisCoins Wallet";
const description =
  "Hold dollars as Texas Stable Dollar, pay at participating dispensaries without an ATM detour, and earn POP rewards on purchases.";

export const Route = createFileRoute("/shoppers")({
  head: () => ({
    meta: [
      { title },
      { name: "description", content: description },
      { property: "og:title", content: "Spend TSD at dispensaries" },
      { property: "og:description", content: "No cashless-ATM fees, no surprise surcharge. Just dollars that work at the counter." },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary" },
    ],
  }),
  component: Shoppers,
});

function Shoppers() {
  return (
    <StoryPage
      eyebrow="For shoppers"
      title="Pay at the counter without the ATM detour"
      intro="You know the routine: card declined, walk to the machine, $3.50 fee, round up to the nearest twenty, carry cash. Texas Stable Dollar (TSD) skips all of it. One TSD is one dollar, it sits in your wallet, and you spend it at shops that accept it."
    >
      <div className="mt-8 flex flex-wrap gap-3">
        <Button asChild size="lg"><Link to="/get-tsd">Get TSD <ArrowRight /></Link></Button>
        <Button asChild size="lg" variant="outline"><Link to="/merchants"><MapPin /> Where to spend it</Link></Button>
      </div>

      <FeatureGrid
        items={[
          { icon: Wallet, title: "A dollar that stays a dollar", body: "TSD doesn't swing with the market. What you load is what you can spend." },
          { icon: Lock, title: "Your business stays yours", body: "No card statement line item. The wallet carries no tracking scripts, and we don't need your shopping list." },
          { icon: Gift, title: "Rewards that follow you", body: "Earn 1 POP for every dollar you spend at NectarPay stores, instead of a punch card per store." },
        ]}
      />

      <section className="mt-10 rounded-2xl border border-border bg-card p-6 sm:mt-16 sm:p-8">
        <h2 className="font-display text-2xl font-semibold sm:text-3xl">Getting started in 3 steps</h2>
        <StepList
          columns={3}
          steps={[
            ["01", "Set up your wallet", "Create a seed phrase and a password. It takes about a minute and nobody else holds your keys."],
            ["02", "Load dollars", "Send USDC on Ethereum or Base to your wallet's own address, or buy TSD from a person on Seeds."],
            ["03", "Scan and pay", "Scan the store's code at the counter and approve the payment on your phone."],
          ]}
        />
        <p className="mt-6 text-sm text-muted-foreground">
          New to all of this? The{" "}
          <Link to="/help" className="font-semibold text-primary underline-offset-4 hover:underline">help page</Link>{" "}
          walks through the wallet in plain language.
        </p>
      </section>
    </StoryPage>
  );
}
