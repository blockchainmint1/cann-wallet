import { useEffect, type ReactNode } from "react";
import { captureGiveLink } from "@/lib/give/favorites";
import { createFileRoute, Link } from "@tanstack/react-router";
import { Loader2 } from "lucide-react";
import { BottomNavSpacer } from "@/components/bottom-nav";
import { OnboardScreen } from "@/components/wallet/onboard-screen";
import { UnlockScreen } from "@/components/wallet/unlock-screen";
import { WalletDashboard } from "@/components/wallet/wallet-dashboard";
import { useWallet } from "@/lib/wallet/wallet-context";

export const Route = createFileRoute("/wallet/")({
  head: () => ({
    meta: [
      { title: "CannabisCoins Wallet — Non-custodial POP wallet" },
      {
        name: "description",
        content:
          "The non-custodial CannabisCoins Wallet. Create a recovery phrase or scan a Cold Storage Coin — your keys stay on your device.",
      },
      { property: "og:title", content: "CannabisCoins Wallet — Non-custodial POP wallet" },
      {
        property: "og:description",
        content:
          "Create a recovery phrase or scan a Cold Storage Coin. Your POP, your keys, your device.",
      },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: WalletPage,
});

function WalletPage() {
  const { status } = useWallet();
  // Keep a "support this cause" link through setup or unlock; the wallet home asks before anything changes.
  useEffect(() => { captureGiveLink(); }, []);

  let body: ReactNode;
  if (status === "loading") {
    return (
      <div className="flex min-h-screen items-center justify-center bg-background">
        <Loader2 className="h-5 w-5 animate-spin text-muted-foreground" />
      </div>
    );
  } else if (status === "none") {
    body = <OnboardScreen />;
  } else if (status === "locked") {
    body = <UnlockScreen />;
  } else {
    body = <WalletDashboard />;
  }

  return (
    <div className="flex min-h-screen flex-col">
      <div className="mx-auto w-full max-w-md px-4 pt-4"><Link to="/" className="text-sm text-muted-foreground hover:text-primary">← CannabisCoins home</Link></div>
      <div className="flex-1">{body}</div>
      {status === "unlocked" ? <BottomNavSpacer /> : null}
    </div>
  );
}
