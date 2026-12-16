import type { ReactNode } from "react";
import { Link } from "@tanstack/react-router";
import { ArrowLeft } from "lucide-react";

type BackTarget = "/wallet" | "/nfc" | "/events" | "/leaderboard";

const BACK_LABEL: Record<BackTarget, string> = {
  "/wallet": "Back to wallet",
  "/nfc": "Back to all cards",
  "/events": "Back to events",
  "/leaderboard": "Back to POP",
};

/** The one header every wallet page uses: round back button, then the page title. */
export function PageHeader({
  title,
  to = "/wallet",
  sticky = false,
  children,
}: {
  title: ReactNode;
  to?: BackTarget;
  sticky?: boolean;
  children?: ReactNode;
}) {
  return (
    <header
      className={`flex h-17 items-center gap-2 border-b border-border px-4 ${
        sticky ? "sticky top-0 z-30 bg-background/90 backdrop-blur-md" : ""
      }`}
    >
      <Link
        to={to}
        aria-label={BACK_LABEL[to]}
        className="inline-flex h-9 w-9 shrink-0 items-center justify-center rounded-full border border-white/15 bg-white/5 text-muted-foreground transition hover:text-foreground"
      >
        <ArrowLeft className="h-4 w-4" />
      </Link>
      <h1 className="min-w-0 flex-1 truncate font-display text-2xl font-bold uppercase tracking-tight">{title}</h1>
      {children}
    </header>
  );
}
