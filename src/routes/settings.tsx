import { toast } from "sonner";
import { WALLET_REMOVED_NOTE, WALLET_REMOVED_PENDING_NOTE } from "@/lib/wallet/vault";
import { PageHeader } from "@/components/page-header";
import { createFileRoute, useNavigate } from "@tanstack/react-router";
import { useEffect, useState } from "react";
import { Loader2 } from "lucide-react";
import { WalletSettings } from "@/components/wallet/wallet-settings";
import { useWallet } from "@/lib/wallet/wallet-context";
import { loadHiddenChains, toggleHiddenChain } from "@/lib/wallet/hidden-chains";
import type { AssetId } from "@/lib/wallet/assets";

export const Route = createFileRoute("/settings")({
  validateSearch: (s: Record<string, unknown>): { link?: string } => ({
    link: typeof s.link === "string" ? s.link : undefined,
  }),
  head: () => ({
    meta: [
      { title: "Wallet Settings — CannabisCoins" },
      {
        name: "description",
        content:
          "Manage your CannabisCoins Wallet: visible assets, recovery phrase, biometrics, notifications and backups.",
      },
      { property: "og:title", content: "Wallet Settings — CannabisCoins" },
      {
        property: "og:description",
        content: "Visible assets, recovery phrase, biometrics, notifications and backups.",
      },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  }),
  component: SettingsPage,
});

function SettingsPage() {
  const { status, lock, forget } = useWallet();
  const navigate = useNavigate();
  const [hidden, setHidden] = useState<AssetId[]>([]);
  const { link } = Route.useSearch();

  useEffect(() => setHidden(loadHiddenChains()), []);

  useEffect(() => {
    if (status === "none") void navigate({ to: "/wallet", replace: true });
  }, [status, navigate]);

  return (
    <div className="min-h-screen bg-background text-foreground">
      <PageHeader title="Settings" />

      <main className="mx-auto w-full max-w-md px-4 pb-16 pt-5">
        {status === "loading" ? (
          <div className="flex justify-center py-16">
            <Loader2 className="h-5 w-5 animate-spin text-muted-foreground" />
          </div>
        ) : (
          <WalletSettings
            hidden={hidden}
            ecosystemLink={link}
            onToggleChain={(id) => setHidden((cur) => toggleHiddenChain(cur, id))}
            onLock={() => {
              lock();
              void navigate({ to: "/wallet" });
            }}
            onForget={() => {
              void forget().then((cleared) => (cleared ? toast.success(WALLET_REMOVED_NOTE) : toast.warning(WALLET_REMOVED_PENDING_NOTE, { duration: 12000 })));
              void navigate({ to: "/wallet", replace: true });
            }}
          />
        )}
      </main>
    </div>
  );
}
