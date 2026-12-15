// Public health read for the starter TXC company wallet: its public address,
// balance and today's count. All of it is already visible on the network; no
// wallet addresses or personal data are returned.
import { createFileRoute } from "@tanstack/react-router";

export const Route = createFileRoute("/api/public/starter-txc-status")({
  server: {
    handlers: {
      GET: async () => {
        try {
          const { admin } = await import("@/lib/nfc-card.server");
          const { starterStatus } = await import("@/lib/starter-txc.server");
          return Response.json(await starterStatus(await admin()), { headers: { "Cache-Control": "public, max-age=60" } });
        } catch {
          return Response.json({ configured: false }, { status: 503, headers: { "Cache-Control": "no-store" } });
        }
      },
    },
  },
});
