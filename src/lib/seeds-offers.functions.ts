import { createServerFn } from "@tanstack/react-start";
import { parseSeedsOffers, SEEDS_OFFERS_URL, type SeedsOffers } from "./seeds-offers";

/** Public read of TSD for sale on Seeds. No wallet data is sent. */
export const listSeedsTsdOffers = createServerFn({ method: "GET" }).handler(async (): Promise<SeedsOffers> => {
  try {
    const res = await fetch(SEEDS_OFFERS_URL, {
      headers: { Accept: "application/json" },
      redirect: "error",
      signal: AbortSignal.timeout(6000),
    });
    if (!res.ok) return { status: "unavailable" };
    return { status: "ok", offers: parseSeedsOffers(await res.json()) };
  } catch {
    return { status: "unavailable" };
  }
});
