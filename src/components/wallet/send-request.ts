import type { AssetId } from "@/lib/wallet/assets";

/** Never reinterpret a request for a fee coin or rewards as a TSD payment. */
export function supportsTsdSend(asset: AssetId | undefined): boolean {
  return asset === undefined || asset === "tsd";
}