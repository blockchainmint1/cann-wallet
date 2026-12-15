// Starter TXC: a one-time 0.1 TXC gift so a wallet holding TSD can pay network
// fees. The request is signed by the wallet's own key and is single-use.
import { createServerFn } from "@tanstack/react-start";
import { z } from "zod";
import { STARTER_TXC_ACTION, type StarterResult } from "./starter-txc";

const Envelope = z.object({
  owner: z.string().regex(/^T[1-9A-HJ-NP-Za-km-z]{25,40}$/),
  ts: z.number().int(),
  action: z.literal(STARTER_TXC_ACTION),
  body: z.string().max(200),
  sig: z.string().min(40).max(200),
});

export const claimStarterTxc = createServerFn({ method: "POST" })
  .inputValidator((d) => Envelope.parse(d))
  .handler(async ({ data }): Promise<StarterResult> => {
    const { openEnvelope } = await import("./bridge/bridge.server");
    const sb = await openEnvelope(data, STARTER_TXC_ACTION);
    const { claimStarter } = await import("./starter-txc.server");
    try {
      return await claimStarter(sb, data.owner);
    } catch (e) {
      console.error("[starter-txc]", e instanceof Error ? e.message : "error");
      return { status: "not_now", reason: "failed" };
    }
  });
