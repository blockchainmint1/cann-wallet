import type { ReactNode } from "react";
import type { LucideIcon } from "lucide-react";
import { BottomNav, BottomNavSpacer } from "@/components/bottom-nav";
import { SiteFooter, SiteHeader } from "@/components/site-chrome";

/** Shared frame for the public story pages (about, shoppers, merchants). */
export function StoryPage({ eyebrow, title, intro, children, wide = true }: { eyebrow: string; title: string; intro: ReactNode; children: ReactNode; wide?: boolean }) {
  return (
    <div className="min-h-screen bg-background text-foreground">
      <SiteHeader />
      <main className="haze-bg">
        <div className={`mx-auto px-5 py-10 sm:px-8 sm:py-16 ${wide ? "max-w-6xl" : "max-w-3xl"}`}>
          <header className="max-w-3xl">
            <p className="font-mono text-xs uppercase tracking-widest text-resin">{eyebrow}</p>
            <h1 className="mt-3 font-display text-4xl font-semibold leading-tight sm:text-5xl">{title}</h1>
            <p className="mt-5 text-lg leading-relaxed text-muted-foreground">{intro}</p>
          </header>
          {children}
        </div>
      </main>
      <SiteFooter />
      <BottomNavSpacer />
      <BottomNav />
    </div>
  );
}

export function FeatureGrid({ items }: { items: { icon: LucideIcon; title: string; body: string }[] }) {
  return (
    <section className="mt-10 grid gap-4 sm:mt-14 sm:grid-cols-2 lg:grid-cols-3">
      {items.map((f) => (
        <div key={f.title} className="rounded-2xl border border-border bg-card p-6">
          <f.icon className="h-6 w-6 text-primary" />
          <h2 className="mt-4 text-lg font-semibold">{f.title}</h2>
          <p className="mt-2 text-sm leading-relaxed text-muted-foreground">{f.body}</p>
        </div>
      ))}
    </section>
  );
}

export function StepList({ steps, columns }: { steps: [string, string, string][]; columns: 3 | 4 }) {
  return (
    <ol className={`mt-6 grid gap-4 sm:grid-cols-2 ${columns === 4 ? "lg:grid-cols-4" : "lg:grid-cols-3"}`}>
      {steps.map(([n, t, b]) => (
        <li key={n} className="rounded-xl border border-border bg-background/60 p-5">
          <span className="font-mono text-sm text-resin">{n}</span>
          <p className="mt-2 font-semibold">{t}</p>
          <p className="mt-1 text-sm leading-relaxed text-muted-foreground">{b}</p>
        </li>
      ))}
    </ol>
  );
}
