import { describe, expect, it } from "vitest";
import { allowedReturnUrl, mayReadBankDetails, sameDelivery, claimReceivingWallet, WALLET_TAKEN, checkedKycLink, customerGate, DAILY_NEW_CUSTOMER_CAP, idemKey, isBridgeHost, kycLinkPath, popupMayCreate, toInstructions, underDailyCap, usdcDepositAllowed, USDC_PILOT_ONLY } from "./bridge.server";

describe("Bridge deposit instructions", () => {
  it("returns nothing when account or routing number is missing", () => {
    expect(toInstructions({ bank_name: "Lead Bank", bank_routing_number: "1" })).toBeNull();
  });
  it("keeps bank details and rails", () => {
    expect(toInstructions({ bank_name: "Lead Bank", bank_account_number: "9", bank_routing_number: "1", payment_rails: ["ach_push", "wire"] })?.rails).toEqual(["ach_push", "wire"]);
  });
});

describe("Bridge identity-check return address", () => {
  const back = "https://cannabiscoins.com/bridge-return?kyc=1";
  it("asks Bridge for the return address and leaves its link untouched", () => {
    expect(kycLinkPath("cust 1", back)).toBe(`/customers/cust%201/kyc_link?redirect_uri=${encodeURIComponent(back)}`);
    expect(kycLinkPath("c", undefined)).toBe("/customers/c/kyc_link");
    const link = "https://bridge.withpersona.com/verify?reference-id=x";
    expect(checkedKycLink(link)).toBe(link);
  });
  it("refuses a return address on another site or page", () => {
    expect(() => allowedReturnUrl("https://evil.example/bridge-return")).toThrow();
    expect(() => allowedReturnUrl("https://cannabiscoins.com/wallet")).toThrow();
    expect(() => allowedReturnUrl("https://cannabiscoins.com.evil.example/bridge-return")).toThrow();
    expect(() => kycLinkPath("c", "https://evil.example/bridge-return")).toThrow();
  });
  it("accepts only our own lovable.app addresses, not anyone's", () => {
    expect(() => allowedReturnUrl("https://someone-else.lovable.app/bridge-return")).toThrow();
    expect(() => allowedReturnUrl("https://pop-perks-passport.lovable.app/bridge-return")).toThrow();
    expect(allowedReturnUrl("https://id-preview--1bbff9b0-9fcd-4b46-8211-734c1738bc17.lovable.app/bridge-return")).toContain("/bridge-return");
  });
  it("refuses links that are not Bridge's", () => {
    expect(() => checkedKycLink("https://withpersona.com.evil.example/verify")).toThrow();
    expect(() => checkedKycLink("http://bridge.withpersona.com/verify")).toThrow();
    expect(isBridgeHost(new URL("https://notbridge.xyz/tos"))).toBe(false);
    expect(isBridgeHost(new URL("https://dashboard.bridge.xyz/tos"))).toBe(true);
  });
});

describe("Bridge bank pay-in readiness", () => {
  const base = (status: string) => [{ name: "base", status }];
  it("needs an approved base endorsement, not just a verified identity", () => {
    expect(customerGate({ status: "active" })).toBe("verifying");
    expect(customerGate({ status: "active", endorsements: base("incomplete") })).toBe("verifying");
    expect(customerGate({ status: "active", endorsements: [{ name: "sepa", status: "approved" }] })).toBe("verifying");
    expect(customerGate({ status: "active", endorsements: base("approved") })).toBe("ready");
  });
  it("blocks restricted, rejected, paused and offboarded customers", () => {
    for (const s of ["deposits_restricted", "rejected", "paused", "offboarded"]) expect(customerGate({ status: s, endorsements: base("approved") })).toBe("blocked");
    expect(customerGate({ status: "under_review", endorsements: base("approved") })).toBe("verifying");
  });
});

describe("Bridge retries and sign-up limits", () => {
  it("changes the retry key when the details change, and only then", async () => {
    const a = await idemKey("nectargive-T1", { email: "a@x.com" });
    expect(a).toBe(await idemKey("nectargive-T1", { email: "a@x.com" }));
    expect(a).not.toBe(await idemKey("nectargive-T1", { email: "b@x.com" }));
  });
  it("stops new sign-ups at the daily ceiling or when the count is unknown", () => {
    expect(underDailyCap(DAILY_NEW_CUSTOMER_CAP - 1)).toBe(true);
    expect(underDailyCap(DAILY_NEW_CUSTOMER_CAP)).toBe(false);
    expect(underDailyCap(null)).toBe(false);
  });
});

describe("USDC address approved-wallet gate", () => {
  const db = (listed: boolean) => ({
    from: (table: string) => {
      expect(table).toBe("bridge_pilot_wallets");
      return { select: () => ({ eq: () => ({ maybeSingle: async () => ({ data: listed ? { owner_address: "approved" } : null }) }) }) };
    },
  });
  it("allows a listed wallet and refuses an unlisted wallet before TSD is called", async () => {
    expect(await usdcDepositAllowed(db(true) as never, "approved", true)).toBe(true);
    expect(await usdcDepositAllowed(db(false) as never, "unlisted", true)).toBe(false);
    // The list was switched off on purpose (auditor clearance, Dec 12): every wallet may ask.
    expect(USDC_PILOT_ONLY).toBe(false);
    expect(await usdcDepositAllowed(db(false) as never, "unlisted")).toBe(true);
  });
});

describe("Bank-detail creation route", () => {
  it("lets the popup route create bank details only while one-tap delivery is off", () => {
    expect(popupMayCreate(false, "0x" + "a".repeat(40), "base")).toBe(true);
    expect(popupMayCreate(false, null, "base")).toBe(false);
    expect(popupMayCreate(true, "0x" + "a".repeat(40), "base")).toBe(false);
  });
});

describe("One wallet receives for one Bridge identity", () => {
  // Stand-in for the unique rule on bridge_customers.receiving_destination.
  const db = () => {
    const rows = new Map<string, string | null>([["ownerA", null], ["ownerB", null]]);
    return { rows, from: () => ({ update: (v: { receiving_destination: string }) => ({ eq: async (_c: string, owner: string) => {
      for (const [o, d] of rows) if (o !== owner && d === v.receiving_destination) return { error: { code: "23505" } };
      rows.set(owner, v.receiving_destination); return { error: null };
    } }) }) };
  };
  it("binds the first identity and refuses a second identity for the same wallet", async () => {
    const sb = db();
    expect(await claimReceivingWallet(sb as never, "ownerA", "TWalletOne")).toBeNull();
    expect(await claimReceivingWallet(sb as never, "ownerB", "TWalletOne")).toBe(WALLET_TAKEN);
    expect(sb.rows.get("ownerB")).toBeNull();
  });
  it("lets the same identity repeat and a different wallet bind elsewhere", async () => {
    const sb = db();
    expect(await claimReceivingWallet(sb as never, "ownerA", "TWalletOne")).toBeNull();
    expect(await claimReceivingWallet(sb as never, "ownerA", "TWalletOne")).toBeNull();
    expect(await claimReceivingWallet(sb as never, "ownerB", "TWalletTwo")).toBeNull();
  });
  it("reports other save failures without calling the wallet taken", async () => {
    const sb = { from: () => ({ update: () => ({ eq: async () => ({ error: { code: "08006" } }) }) }) };
    expect(await claimReceivingWallet(sb as never, "ownerA", "TWalletOne")).toBe("Couldn't save your receiving wallet. Try again.");
  });
});

describe("A failed delivery re-check sticks", () => {
  const landing = `0x${"a".repeat(40)}`;
  it("passes only when TSD still returns the saved landing address and network", () => {
    expect(sameDelivery(landing.toUpperCase().replace("0X", "0x"), ["base"], landing, "base")).toBe(true);
    expect(sameDelivery(`0x${"b".repeat(40)}`, ["base"], landing, "base")).toBe(false);
    expect(sameDelivery(landing, ["ethereum"], landing, "base")).toBe(false);
    expect(sameDelivery(landing, ["base"], null, "base")).toBe(false);
    expect(sameDelivery(landing, ["base"], landing, "solana")).toBe(false);
  });
  it("withholds saved bank details while a failed check is on record, also after a reload", () => {
    expect(mayReadBankDetails(false, null)).toBe(true);
    expect(mayReadBankDetails(false, "2026-12-09T19:00:00Z")).toBe(false);
    expect(mayReadBankDetails(true, null)).toBe(false);
  });
});
