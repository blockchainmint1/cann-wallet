import { useEffect } from "react";
import { hmeRef } from "@/lib/hme";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import {
  Outlet,
  Link,
  createRootRouteWithContext,
  useRouter,
  HeadContent,
  Scripts,
} from "@tanstack/react-router";
import { Toaster } from "sonner";
import { AuthProvider } from "@/hooks/use-auth";
import { WalletProvider } from "@/lib/wallet/wallet-context";
import { PasswordApprovalDialog } from "@/components/wallet/password-approval-dialog";
import { initNativeShell } from "@/lib/native/shell";
import { OfflineGate } from "@/components/offline-gate";
import { NearbyAlerts } from "@/components/nearby-alerts";
import { InstallInstructionsAutoPopup } from "@/components/install-app-prompt";
import { useEcosystemSites } from "@/lib/ecosystem/sites";


import appCss from "../styles.css?url";

function NotFoundComponent() {
  return (
    <div className="flex min-h-screen items-center justify-center bg-background px-4">
      <div className="max-w-md text-center">
        <h1 className="text-7xl font-bold text-foreground">404</h1>
        <h2 className="mt-4 text-xl font-semibold text-foreground">Page not found</h2>
        <p className="mt-2 text-sm text-muted-foreground">
          The page you're looking for doesn't exist or has been moved.
        </p>
        <div className="mt-6">
          <Link
            to="/"
            className="inline-flex items-center justify-center rounded-md bg-primary px-4 py-2 text-sm font-medium text-primary-foreground transition-colors hover:bg-primary/90"
          >
            Go home
          </Link>
        </div>
      </div>
    </div>
  );
}

function ErrorComponent({ error, reset }: { error: unknown; reset: () => void }) {
  console.error(error);
  const router = useRouter();

  return (
    <div className="flex min-h-screen items-center justify-center bg-background px-4">
      <div className="max-w-md text-center">
        <h1 className="text-xl font-semibold tracking-tight text-foreground">
          This page didn't load
        </h1>
        <p className="mt-2 text-sm text-muted-foreground">
          Something went wrong on our end. You can try refreshing or head back home.
        </p>
        <div className="mt-6 flex flex-wrap justify-center gap-2">
          <button
            onClick={() => {
              router.invalidate();
              reset();
            }}
            className="inline-flex items-center justify-center rounded-md bg-primary px-4 py-2 text-sm font-medium text-primary-foreground transition-colors hover:bg-primary/90"
          >
            Try again
          </button>
          <a
            href="/"
            className="inline-flex items-center justify-center rounded-md border border-input bg-background px-4 py-2 text-sm font-medium text-foreground transition-colors hover:bg-accent"
          >
            Go home
          </a>
        </div>
      </div>
    </div>
  );
}

export const Route = createRootRouteWithContext<{ queryClient: QueryClient }>()({
  head: () => ({
    meta: [
      { charSet: "utf-8" },
      { name: "viewport", content: "width=device-width, initial-scale=1, viewport-fit=cover" },
      { name: "google-site-verification", content: "MFLZfKLuP3jN4CvPZmT4lhReUvqBzzuJqvb97VI6aG8" },
      { title: "CannabisCoins Wallet — Cash that works for cannabis" },
      { name: "description", content: "The cannabis wallet for Texas Stable Dollar (TSD). Get TSD with USDC or from real people, and pay at the counter in minutes." },
      { name: "theme-color", content: "#06110B" },
      { name: "apple-mobile-web-app-capable", content: "yes" },
      { name: "mobile-web-app-capable", content: "yes" },
      { name: "apple-mobile-web-app-status-bar-style", content: "black-translucent" },
      { name: "apple-mobile-web-app-title", content: "Cannabis Coins" },
      { property: "og:title", content: "CannabisCoins Wallet — Cash that works for cannabis" },
      { property: "og:description", content: "The cannabis wallet for Texas Stable Dollar (TSD). Get TSD with USDC or from real people, and pay at the counter in minutes." },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
      { name: "twitter:title", content: "CannabisCoins Wallet — Cash that works for cannabis" },
      { name: "twitter:description", content: "The cannabis wallet for Texas Stable Dollar (TSD). Get TSD with USDC or from real people, and pay at the counter in minutes." },
    ],
    links: [
      { rel: "preconnect", href: "https://fonts.googleapis.com" },
      { rel: "preconnect", href: "https://fonts.gstatic.com", crossOrigin: "anonymous" },
      { rel: "preconnect", href: "https://api.fontshare.com" },
      { rel: "stylesheet", href: "https://api.fontshare.com/v2/css?f[]=clash-display@500,600,700&f[]=satoshi@400,500,700,900&f[]=general-sans@400,500,600,700&display=swap" },
      { rel: "stylesheet", href: "https://fonts.googleapis.com/css2?family=Fraunces:wght@400;600;700&family=Inter:wght@400;500;600;700&family=JetBrains+Mono:wght@400;600&display=swap" },
      { rel: "stylesheet", href: appCss },
      { rel: "manifest", href: "/manifest.json" },
      { rel: "apple-touch-icon", href: "/apple-touch-icon.png" },
      { rel: "icon", type: "image/png", sizes: "32x32", href: "/favicon-32.png" },
      { rel: "icon", type: "image/png", sizes: "64x64", href: "/favicon.png" },
    ],
  }),
  shellComponent: RootShell,
  component: RootComponent,
  notFoundComponent: NotFoundComponent,
  errorComponent: ErrorComponent,
});

function RootShell({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en">
      <head>
        <HeadContent />
      </head>
      <body>
        {children}
        <Scripts />
      </body>
    </html>
  );
}

function RootComponent() {
  const { queryClient } = Route.useRouteContext();
  useEcosystemSites();

  useEffect(() => {
    // Remember an Honest Money referral code from whichever page the visitor lands on.
    hmeRef();
    void initNativeShell();
    void import("@/lib/pwa-register").then((m) => m.registerOfflineSupport());
  }, []);

  return (
    <QueryClientProvider client={queryClient}>
      <AuthProvider>
        <WalletProvider>
          <div className="native-scroll">
            <Outlet />
          </div>
          <OfflineGate />
          <NearbyAlerts />
          <InstallInstructionsAutoPopup />
          <PasswordApprovalDialog />
          <Toaster richColors position="top-center" />
        </WalletProvider>
      </AuthProvider>
    </QueryClientProvider>
  );
}

