import { createFileRoute, Link } from "@tanstack/react-router";
import { ArrowRight } from "lucide-react";
import { Button } from "@/components/ui/button";
import { StoryPage } from "@/components/story-page";

const title = "Our history — from CANN in 2014 to today | CannabisCoins Wallet";
const description =
  "CannabisCoins started in the 2014 era of CANN, the original marijuana cryptocurrency. Here's what that experiment got right, what it got wrong, and why the wallet now runs on a stable dollar.";

export const Route = createFileRoute("/about")({
  head: () => ({
    meta: [
      { title },
      { name: "description", content: description },
      { property: "og:title", content: "From CANN in 2014 to CannabisCoins Wallet" },
      { property: "og:description", content: "The original cannabis cryptocurrency had the right idea and the wrong instrument. We kept the mission and fixed the money." },
      { property: "og:type", content: "article" },
      { name: "twitter:card", content: "summary" },
    ],
  }),
  component: About,
});

const TIMELINE = [
  {
    when: "2014",
    what: "The original marijuana cryptocurrency",
    body: "CannabisCoin (CANN) was announced publicly in June 2014 as an open-source, community-run proof-of-work coin using the X11 algorithm. The pitch was simple and, at the time, radical: an industry that banks refuse to serve should have money of its own.",
  },
  {
    when: "2014–2015",
    what: "The CANNdy era",
    body: "The community promoted a \"1 CANN = 1 gram\" concept with dispensary tie-ins under the CANNdy name. It was a marketing campaign rather than a guaranteed redemption, but it was the first serious attempt to price real cannabis in crypto.",
  },
  {
    when: "2015–2022",
    what: "The lesson",
    body: "CANN's price moved with the whole altcoin market: an all-time high near $0.60 in December 2017 and a long slide afterward. You cannot run a register on money that can lose a third of its value between opening and close. The mission was right; the instrument wasn't.",
  },
  {
    when: "2023–2026",
    what: "Preserving the record",
    body: "The legacy site, wallet software, branding and announcement threads are being preserved as a public historical archive so the early record doesn't quietly disappear.",
  },
  {
    when: "Now",
    what: "A wallet on a stable dollar",
    body: "Rather than issue another coin, CannabisCoins is now a wallet for Texas Stable Dollar (TSD), a dollar token on the TEXITcoin Omni layer. Same problem, solved with money that holds still.",
  },
];

function About() {
  return (
    <StoryPage
      wide={false}
      eyebrow="Our history"
      title="Twelve years of trying to fix cannabis money"
      intro="CannabisCoins isn't a new idea with a new domain. It comes out of the original 2014 CannabisCoin community, one of the first crypto projects built for a specific, real industry rather than for a chart."
    >
      <section className="mt-10 rounded-2xl border border-border bg-card p-6 sm:p-8">
        <p className="font-mono text-xs uppercase tracking-widest text-resin">The original message, recovered</p>
        <h2 className="mt-3 font-display text-2xl font-semibold">&ldquo;Defund the War on Nature&rdquo;</h2>
        <p className="mt-4 text-sm leading-relaxed text-muted-foreground">
          That was the banner across the top of this site a decade ago, under the Latin motto <em>abusus non tollit usum</em>: abuse does not remove use. The argument ran like this: cannabis and hemp were part of civilization for thousands of years, mandated by law in colonial America for rope, cloth and sails, and only criminalized in the twentieth century once industrial, chemical and banking interests found the plant inconvenient. Prohibition then became its own industry, with billions a year flowing to police, prosecute and incarcerate people over a plant.
        </p>
        <p className="mt-4 text-sm leading-relaxed text-muted-foreground">
          The conclusion was the part that still matters here: the same dollars the trade is forced to run on are the dollars that fund the raids, the seizures and the enforcement. So the most direct action available to a farmer, a dispensary or a customer is to move value outside that system: silver, copper, gold and crypto. Every dollar taken out of the banking network is one that can&rsquo;t be seized or spent on enforcement.
        </p>
        <p className="mt-4 border-l-2 border-resin pl-4 font-display text-lg font-semibold">Ditch the dollar and defund the war.</p>
        <p className="mt-4 text-sm leading-relaxed text-muted-foreground">
          CannabisCoins Wallet is that idea grown up. The old version asked people to hold something volatile as a protest. This one gives farmers, dispensaries and customers money that holds a dollar, settles in minutes, and sits in a wallet only they hold the keys to.
        </p>
      </section>

      <ol className="mt-10 space-y-4">
        {TIMELINE.map((t) => (
          <li key={t.when} className="rounded-2xl border border-border bg-card p-6">
            <span className="font-mono text-sm text-resin">{t.when}</span>
            <h2 className="mt-2 font-display text-xl font-semibold">{t.what}</h2>
            <p className="mt-3 text-sm leading-relaxed text-muted-foreground">{t.body}</p>
          </li>
        ))}
      </ol>

      <section className="mt-10 rounded-2xl border border-resin/40 bg-card p-6">
        <h2 className="font-display text-xl font-semibold">CANN and TSD are not the same thing</h2>
        <p className="mt-3 text-sm leading-relaxed text-muted-foreground">
          <strong className="text-foreground">CANN</strong> is the historical 2014 proof-of-work coin with a floating market price, preserved for the record and not an active offering from us. <strong className="text-foreground">TSD</strong> is Texas Stable Dollar, the dollar token this wallet holds and spends. Holding one does not entitle you to the other.
        </p>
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
