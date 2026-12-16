// Receiving-only registration with TSD Bridge (protocol tsd-partner-deposit-v1).
// Client-safe: the wallet signs this exact text on-device; the server rebuilds it.
export const TSD_RECEIVING_ORIGIN = "https://tsd.honest.money";
export const TSD_RECEIVING_PARTNER = "cannabiscoins";

/** Canonical message, UTF-8, no trailing newline. */
export function receivingMessage(destination: string, nonce: string, issuedAt: string): string {
  return [
    "Texas Stable Dollar — permanent receiving-only registration",
    "Protocol: tsd-partner-deposit-v1",
    `Bridge: ${TSD_RECEIVING_ORIGIN}`,
    `Partner: ${TSD_RECEIVING_PARTNER}`,
    `Destination: ${destination}`,
    `Nonce: ${nonce}`,
    `Issued: ${issuedAt}`,
  ].join("\n");
}

/** TSD Bridge refuses an approval dated even a moment ahead of its own clock, so
 *  the approval is dated from our server's clock, a few seconds back, never the phone's. */
export function receivingIssuedAt(serverNowMs: number): string {
  return new Date(serverNowMs - 5_000).toISOString();
}

/** Saved bank details may be shown only to the wallet they were registered for. */
export function registeredForWallet(receivingDestination: string | null | undefined, walletAddress: string | null | undefined): boolean {
  return Boolean(receivingDestination && walletAddress && receivingDestination === walletAddress);
}
