import { Link } from "@tanstack/react-router";
import { HelpCircle, Wallet } from "lucide-react";
import { Button } from "@/components/ui/button";
import { InstallButton } from "@/components/install-app-prompt";
import logo from "@/assets/cryptopop-logo.png";

export function SiteHeader() {
  return (
    <header className="mx-auto flex max-w-6xl items-center justify-between gap-3 px-5 py-4 sm:px-8">
      <Link to="/" aria-label="CannabisCoins Wallet home" className="flex min-w-0 items-center gap-2.5">
        <img src={logo} alt="" width={40} height={40} className="h-10 w-10 shrink-0 object-contain" />
        <span className="truncate font-display text-lg font-semibold">Cannabis<span className="text-primary">Coins</span></span>
      </Link>
      <div className="flex shrink-0 items-center gap-2">
        <InstallButton />
        <Button asChild variant="ghost" size="icon" className="hidden sm:inline-flex"><Link to="/help" aria-label="Help" title="Help"><HelpCircle /></Link></Button>
        <Button asChild variant="outline" size="sm"><Link to="/wallet" aria-label="My wallet"><Wallet /> <span className="hidden sm:inline">My wallet</span></Link></Button>
      </div>
    </header>
  );
}

export function SiteFooter() {
  return (
    <footer className="border-t border-border">
      <div className="mx-auto flex max-w-6xl flex-col gap-3 px-5 py-6 text-sm text-muted-foreground sm:flex-row sm:items-center sm:justify-between sm:px-8">
        <p>
          Part of the{" "}
          <a href="https://honest.money" target="_blank" rel="noopener noreferrer" className="text-primary underline-offset-4 hover:underline">honest.money ecosystem</a>
        </p>
        <nav aria-label="Site" className="flex flex-wrap gap-x-5 gap-y-2">
          <Link to="/about" className="hover:text-foreground">About</Link>
          <Link to="/shoppers" className="hover:text-foreground">Shoppers</Link>
          <Link to="/for-merchants" className="hover:text-foreground">Merchants</Link>
          <Link to="/events" className="hover:text-foreground">Events</Link>
          <Link to="/terms" className="hover:text-foreground">Terms</Link>
          <Link to="/privacy" className="hover:text-foreground">Privacy</Link>
          <Link to="/manifesto" className="hover:text-foreground">Manifesto</Link>
        </nav>
      </div>
    </footer>
  );
}
