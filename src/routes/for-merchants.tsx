import { createFileRoute, Link } from "@tanstack/react-router";
import { ArrowRight, Banknote, Clock, ExternalLink, MapPin, Receipt, ShieldCheck, Store, Truck } from "lucide-react";
import { Button } from "@/components/ui/button";
import { FeatureGrid, StepList, StoryPage } from "@/components/story-page";

const title = "Accept TSD at your dispensary — CannabisCoins Wallet";
const description =
  "Take Texas Stable Dollar at the register: predictable cost, no chargebacks and less cash on the premises, with NectarPay running the counter.";

export const Route = createFileRoute("/for-merchants")({
  head: () => ({
    meta: [
      { title },
      { name: "description", content: description },
      { property: "og:title", content: "Accept TSD at your dispensary" },
      { property: "og:description", content: "Lower fees, no chargebacks and less cash on the premises: money that behaves for an industry the banks avoid." },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary" },
    ],
  }),
  component: ForMerchants,
});

function ForMerchants() {
  return (
    <StoryPage
      eyebrow="For merchants"
      title="Stop paying a premium to be in a legal business"
      intro={<>Cash pickups, cashless-ATM workarounds and 4% &ldquo;compliance&rdquo; surcharges all exist because the card networks won&rsquo;t touch cannabis. Texas Stable Dollar (TSD) sidesteps the whole arrangement: a customer pays in dollars, you receive dollars, and nobody can reverse it three weeks later.</>}
    >
      <FeatureGrid
        items={[
          { icon: Receipt, title: "Predictable cost", body: "Network fees are pennies per transfer. No interchange tiers, no monthly minimums, no surprise reserve holds." },
          { icon: ShieldCheck, title: "No chargebacks", body: "A TSD payment is final when it confirms. Friendly fraud stops being a line item in your P&L." },
          { icon: Clock, title: "Paid around the clock", body: "Payments arrive nights, weekends and holidays included. Hold TSD as dollars for as long as you like." },
          { icon: Truck, title: "Less cash on premises", body: "Fewer armored pickups, smaller safes, and less risk for your staff at close." },
          { icon: Banknote, title: "Clean books", body: "Every payment has an on-chain record you can reconcile against your POS." },
          { icon: Store, title: "Works alongside what you have", body: "TSD is another tender type at the register, not a rip-and-replace of your current setup." },
        ]}
      />

      <section className="mt-10 rounded-2xl border border-border bg-card p-6 sm:mt-16 sm:p-8">
        <h2 className="font-display text-2xl font-semibold sm:text-3xl">The register side: NectarPay</h2>
        <p className="mt-4 max-w-3xl leading-relaxed text-muted-foreground">
          CannabisCoins Wallet is what your customers carry. NectarPay runs the counter: the checkout your staff use, receipts, settlement reports and a dashboard your bookkeeper can actually use. If you want TSD in your shop, that&rsquo;s the front door.
        </p>
        <StepList
          columns={4}
          steps={[
            ["01", "Get in touch", "Tell NectarPay your locations, volume and POS."],
            ["02", "Get set up", "NectarPay sets up your checkout and your TSD wallet."],
            ["03", "Train in an hour", "Staff learn one new button. That's the training."],
            ["04", "Get listed", "Your shop appears in the wallet's store list and map."],
          ]}
        />
        <div className="mt-8 flex flex-wrap gap-3">
          <Button asChild size="lg"><a href="https://app.nectar-pay.com" target="_blank" rel="noopener noreferrer">Start with NectarPay <ExternalLink /></a></Button>
          <Button asChild size="lg" variant="outline"><Link to="/merchants"><MapPin /> See stores taking TSD</Link></Button>
        </div>
      </section>

      <section className="mt-10 max-w-3xl sm:mt-16">
        <h2 className="font-display text-2xl font-semibold">The honest caveats</h2>
        <ul className="mt-4 list-disc space-y-3 pl-5 leading-relaxed text-muted-foreground">
          <li>TSD is a payment rail, not a licence. Your state&rsquo;s cannabis rules, taxes and reporting obligations don&rsquo;t change.</li>
          <li>Transfers are final. Refunds are something you issue deliberately, not something a processor claws back.</li>
          <li>Cashing out to a bank is arranged with NectarPay. Ask about fees and timing before you rely on it.</li>
        </ul>
        <p className="mt-8"><Link to="/shoppers" className="inline-flex items-center gap-2 font-semibold text-primary underline-offset-4 hover:underline">What your customers see <ArrowRight className="h-4 w-4" /></Link></p>
      </section>
    </StoryPage>
  );
}
