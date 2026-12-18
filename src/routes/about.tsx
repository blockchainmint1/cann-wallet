import { createFileRoute, Link } from "@tanstack/react-router";
import { ArrowRight } from "lucide-react";
import { Button } from "@/components/ui/button";
import { StoryPage } from "@/components/story-page";

const title = "Our history — silver coins, not CANN | CannabisCoins Wallet";
const description =
  "CannabisCoins began with physical silver cannabis coins, not cryptocurrency. We are not CannabisCoin (CANN) and have no affiliation with CANN or other independent cannabis-crypto projects.";

export const Route = createFileRoute("/about")({
  head: () => ({
    meta: [
      { title },
      { name: "description", content: description },
      { property: "og:title", content: "CannabisCoins began with silver, not CANN" },
      { property: "og:description", content: "Our roots are physical silver cannabis coins. Earlier cannabis cryptocurrencies deserve a nod, but they are separate projects and they are not us." },
      { property: "og:type", content: "article" },
      { name: "twitter:card", content: "summary" },
    ],
  }),
  component: About,
});

function About() {
  return (
    <StoryPage
      wide={false}
      eyebrow="Our history"
      title="Silver coins first. A stable-dollar wallet today."
      intro="CannabisCoins began with real, physical silver cannabis coins—not CANN, and not a cryptocurrency. Today, the name belongs to an independent wallet for Texas Stable Dollar (TSD)."
    >
      <section className="mt-10 rounded-2xl border border-border bg-card p-6 sm:p-8">
        <p className="font-mono text-xs uppercase tracking-widest text-resin">Where the name comes from</p>
        <h2 className="mt-3 font-display text-2xl font-semibold">Real silver. Real coins. No blockchain.</h2>
        <p className="mt-4 text-sm leading-relaxed text-muted-foreground">
          Back in the day, these sites were built around making silver cannabis coins: physical pieces you could hold, not digital tokens. That is the history behind the CannabisCoins name, and it is where our story starts.
        </p>
        <p className="mt-4 text-sm leading-relaxed text-muted-foreground">
          The move into digital payments came much later. It did not come from CANN or any other cannabis cryptocurrency project.
        </p>
      </section>

      <section className="mt-6 rounded-2xl border border-border bg-card p-6 sm:p-8">
        <p className="font-mono text-xs uppercase tracking-widest text-resin">Credit where it is due</p>
        <h2 className="mt-3 font-display text-2xl font-semibold">A nod to the early cannabis crypto projects.</h2>
        <p className="mt-4 text-sm leading-relaxed text-muted-foreground">
          CannabisCoin (CANN), PotCoin (POT), HempCoin (THC), and others recognized a real problem: cannabis businesses needed better ways to move money. They experimented with their own cryptocurrencies and communities. Those early efforts deserve acknowledgment.
        </p>
        <p className="mt-4 text-sm leading-relaxed text-muted-foreground">
          Acknowledgment is not affiliation. Their work is part of the wider history of cannabis and crypto, not part of our company&rsquo;s history.
        </p>
      </section>

      <section className="mt-6 rounded-2xl border border-resin/40 bg-card p-6 sm:p-8">
        <h2 className="font-display text-2xl font-semibold">CANN is not us. Neither are the others.</h2>
        <p className="mt-4 text-sm leading-relaxed text-muted-foreground">
          <strong className="text-foreground">Neither CannabisCoins nor the people behind it have any affiliation with CANN, PotCoin, HempCoin, or any other independent cannabis-coin crypto project.</strong> We did not create those coins, do not issue them, and do not share their technology, wallets, teams, communities, or obligations.
        </p>
        <p className="mt-4 text-sm leading-relaxed text-muted-foreground">
          A similar name or theme does not mean a shared project. If you hold CANN or another cannabis-themed token, it is not a CannabisCoins product, it is not TSD, and it does not convert into TSD here.
        </p>
      </section>

      <section className="mt-10">
        <p className="font-mono text-xs uppercase tracking-widest text-primary">What carried forward</p>
        <h2 className="mt-3 font-display text-2xl font-semibold">The same need. A different instrument.</h2>
        <p className="mt-4 leading-relaxed text-muted-foreground">
          Cannabis businesses have spent years dealing with too much cash and too few dependable payment options. Physical silver offered tangible value outside the banking system. This wallet uses a different tool for everyday payments: TSD, a dollar token designed to hold its dollar value.
        </p>
        <p className="mt-4 leading-relaxed text-muted-foreground">
          We are not issuing another cannabis coin. CannabisCoins Wallet holds and spends TSD on the TEXITcoin Omni layer, with your keys under your control.
        </p>
      </section>

      <section className="mt-10 rounded-2xl border border-border bg-card p-6">
        <h2 className="font-display text-xl font-semibold">The names, plainly</h2>
        <dl className="mt-4 space-y-4 text-sm leading-relaxed">
          <div>
            <dt className="font-semibold text-foreground">CannabisCoins</dt>
            <dd className="mt-1 text-muted-foreground">Our name, rooted in physical silver cannabis coins and now used for this wallet.</dd>
          </div>
          <div>
            <dt className="font-semibold text-foreground">CANN and other cannabis cryptocurrencies</dt>
            <dd className="mt-1 text-muted-foreground">Separate projects by other people. Not our coins, not our wallet, not us.</dd>
          </div>
          <div>
            <dt className="font-semibold text-foreground">TSD</dt>
            <dd className="mt-1 text-muted-foreground">Texas Stable Dollar, the dollar token this wallet holds and spends.</dd>
          </div>
        </dl>
      </section>

      <section className="mt-10">
        <h2 className="font-display text-2xl font-semibold">Where we&rsquo;re going</h2>
        <p className="mt-4 leading-relaxed text-muted-foreground">
          TSD is the money. The rest of the stack is being built alongside it: NectarPay for dispensary merchant services at the register, POP rewards for shoppers, and the TEXITcoin Omni layer underneath it all. It&rsquo;s part of the{" "}
          <a href="https://honest.money" target="_blank" rel="noopener noreferrer" className="font-semibold text-primary underline-offset-4 hover:underline">honest.money</a>{" "}
          ecosystem: money you can audit and actually spend.
        </p>
        <div className="mt-8 flex flex-wrap gap-3">
          <Button asChild size="lg"><Link to="/manifesto">Read the manifesto <ArrowRight /></Link></Button>
          <Button asChild size="lg" variant="outline"><Link to="/get-tsd">Get TSD</Link></Button>
        </div>
      </section>
    </StoryPage>
  );
}
