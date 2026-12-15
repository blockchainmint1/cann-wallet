/**
 * The "Back up your new wallet" offer on the wallet home.
 * "Not now" lasts for the visit: it is forgotten when the wallet locks, is removed, or the page reloads.
 * It never marks the wallet as backed up.
 */
let skippedThisVisit = false;

export function backupOfferSkipped(): boolean {
  return skippedThisVisit;
}

export function skipBackupOffer(): void {
  skippedThisVisit = true;
}

export function resetBackupOfferSkip(): void {
  skippedThisVisit = false;
}

export function shouldOfferBackup(a: {
  checked: boolean;
  origin: string | null | undefined;
  backedUp: boolean;
  skipped: boolean;
}): boolean {
  return a.checked && a.origin === "generated" && !a.backedUp && !a.skipped;
}
