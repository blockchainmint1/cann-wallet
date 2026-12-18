import { useEffect, useState } from "react";
import { Pause, Play, Sparkles, Sprout } from "lucide-react";
import { Button } from "@/components/ui/button";

const waitingQuotes = [
  { text: "Cannabis always made me calm.", by: "Willie Nelson" },
  { text: "Herb is the unification.", by: "Bob Marley" },
  { text: "Marijuana is an herb and a flower.", by: "Willie Nelson" },
  { text: "When you smoke herb, it reveals you to yourself.", by: "Bob Marley" },
] as const;

/** A playful, honest waiting room while the public Seeds seller list is slow. */
export function SeedsWaiting() {
  const [playing, setPlaying] = useState(false);
  const [index, setIndex] = useState(0);

  // Reduced-motion visitors get the first message and a still garden by default.
  useEffect(() => {
    const preference = window.matchMedia("(prefers-reduced-motion: reduce)");
    const syncPreference = () => setPlaying(!preference.matches);
    syncPreference();
    preference.addEventListener("change", syncPreference);
    return () => preference.removeEventListener("change", syncPreference);
  }, []);

  useEffect(() => {
    if (!playing) return;
    const timer = window.setInterval(() => {
      setIndex((current) => (current + 1) % waitingQuotes.length);
    }, 4200);
    return () => window.clearInterval(timer);
  }, [playing]);

  const quote = waitingQuotes[index] ?? waitingQuotes[0];

  return (
    <div data-testid="seeds-waiting" className="mt-5 overflow-hidden rounded-2xl border border-primary/25 bg-background/60">
      <span role="status" className="sr-only">Looking for sellers on Seeds.</span>
      <div className={`seeds-garden${playing ? "" : " seeds-garden-paused"}`} aria-hidden="true">
        <div className="seeds-garden-glow" />
        <Sparkles className="seeds-sparkle seeds-sparkle-one" />
        <Sparkles className="seeds-sparkle seeds-sparkle-two" />
        <Sparkles className="seeds-sparkle seeds-sparkle-three" />
        <div className="seeds-coin"><span>TSD</span></div>
        <div className="seeds-sprout"><Sprout /></div>
        <div className="seeds-soil"><span /><span /><span /><span /><span /></div>
      </div>
      <div className="p-4 sm:p-5">
        <div className="grid grid-cols-[minmax(0,1fr)_auto] items-center gap-3">
          <p className="min-w-0 font-display text-lg font-semibold">Growing your seller list…</p>
          <Button
            type="button"
            variant="ghost"
            size="sm"
            className="shrink-0 text-muted-foreground"
            onClick={() => setPlaying((current) => !current)}
          >
            {playing ? <Pause /> : <Play />}
            {playing ? "Pause" : "Play"}
          </Button>
        </div>
        <div key={index} className="seeds-quote mt-3 min-h-[4.5rem]">
          <blockquote className="text-sm leading-relaxed text-foreground">“{quote.text}”</blockquote>
          <cite className="mt-1 block font-mono text-[11px] uppercase tracking-widest text-accent not-italic">— {quote.by}</cite>
        </div>
        <p className="mt-3 font-mono text-[11px] uppercase tracking-widest text-muted-foreground">
          Live seller list · Seeds can take up to 20 seconds
        </p>
      </div>
    </div>
  );
}
