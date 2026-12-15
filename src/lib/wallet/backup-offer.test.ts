import { beforeEach, describe, expect, it } from "vitest";
import { backupOfferSkipped, resetBackupOfferSkip, shouldOfferBackup, skipBackupOffer } from "./backup-offer";

const base = { checked: true, origin: "generated", backedUp: false, skipped: false };

describe("backup offer for a newly created wallet", () => {
  beforeEach(() => resetBackupOfferSkip());

  it("is offered to a new-phrase wallet that has no backup", () => {
    expect(shouldOfferBackup(base)).toBe(true);
  });

  it("is not offered for coin or imported wallets, once backed up, or before the saved marker is read", () => {
    expect(shouldOfferBackup({ ...base, origin: "coin" })).toBe(false);
    expect(shouldOfferBackup({ ...base, origin: "imported" })).toBe(false);
    expect(shouldOfferBackup({ ...base, backedUp: true })).toBe(false);
    expect(shouldOfferBackup({ ...base, checked: false })).toBe(false);
  });

  it("stays away for the rest of the visit after Not now", () => {
    skipBackupOffer();
    expect(shouldOfferBackup({ ...base, skipped: backupOfferSkipped() })).toBe(false);
  });

  it("returns after the wallet locks", () => {
    skipBackupOffer();
    resetBackupOfferSkip();
    expect(shouldOfferBackup({ ...base, skipped: backupOfferSkipped() })).toBe(true);
  });
});
