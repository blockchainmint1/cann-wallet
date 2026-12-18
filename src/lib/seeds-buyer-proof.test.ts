import { describe, expect, it } from "vitest";
import {
  SEEDS_BUYER_ACCESS_ENABLED,
  seedsBuyerProofMessage,
  signSeedsBuyerProof,
  type SeedsBuyerChallenge,
} from "./seeds-buyer-proof";
import { deriveTxcAddress } from "./wallet";
import { verifyTxcMessage } from "./wallet/txc-message";

const phrase = "abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about";
const otherPhrase = "legal winner thank year wave sausage worth useful legal winner thank yellow";
const address = deriveTxcAddress(phrase);
const offer = "0b6f1c7e-1111-4222-8333-444455556666";
const now = 1_800_000_000;
const challenge: SeedsBuyerChallenge = {
  challengeId: "ch_0123456789abcdef",
  nonce: "AAAAAAAAAAAAAAAAAAAAAA",
  expires: now + 120,
  offerId: offer,
  address,
};

describe("Seeds buyer proof (wallet-only buyer identity)", () => {
  it("stays switched off until both sides pass the audit", () => {
    expect(SEEDS_BUYER_ACCESS_ENABLED).toBe(false);
  });

  it("signs exactly the agreed text, bound to Seeds, this app, the listing, the address and the challenge", () => {
    expect(seedsBuyerProofMessage(challenge)).toBe(
      [
        "Seeds P2P buyer access v1",
        "audience: https://seeds.honest.money",
        "app: cann",
        "origin: https://cannabiscoins.com",
        "purpose: p2p_buy",
        `address: ${address}`,
        `offer: ${offer}`,
        "challenge: ch_0123456789abcdef",
        "nonce: AAAAAAAAAAAAAAAAAAAAAA",
        `expires: ${now + 120}`,
      ].join("\n"),
    );
  });

  it("produces a signature only this wallet's receiving address verifies", () => {
    const proof = signSeedsBuyerProof(phrase, challenge, offer, now);
    expect(proof).toMatchObject({ address, offerId: offer, challengeId: challenge.challengeId });
    const message = seedsBuyerProofMessage(challenge);
    expect(verifyTxcMessage(address, message, proof.signature)).toBe(true);
    expect(verifyTxcMessage(deriveTxcAddress(otherPhrase), message, proof.signature)).toBe(false);
  });

  it("does not verify once the listing, challenge, nonce or expiry is altered", () => {
    const { signature } = signSeedsBuyerProof(phrase, challenge, offer, now);
    const altered: SeedsBuyerChallenge[] = [
      { ...challenge, offerId: "0b6f1c7e-1111-4222-8333-444455556667" },
      { ...challenge, challengeId: "ch_0123456789abcdeg" },
      { ...challenge, nonce: "AAAAAAAAAAAAAAAAAAAAAB" },
      { ...challenge, expires: now + 121 },
    ];
    for (const c of altered) expect(verifyTxcMessage(address, seedsBuyerProofMessage(c), signature)).toBe(false);
  });

  it("refuses a challenge for another wallet or another listing than the one tapped", () => {
    expect(() => signSeedsBuyerProof(otherPhrase, challenge, offer, now)).toThrow(/different wallet/);
    expect(() => signSeedsBuyerProof(phrase, challenge, "0b6f1c7e-1111-4222-8333-444455556667", now)).toThrow(/different listing/);
  });

  it("refuses an expired challenge and one that lasts longer than five minutes", () => {
    expect(() => signSeedsBuyerProof(phrase, { ...challenge, expires: now }, offer, now)).toThrow(/expired/);
    expect(() => signSeedsBuyerProof(phrase, { ...challenge, expires: now + 301 }, offer, now)).toThrow(/too long/);
  });

  it("refuses values that could add or change a signed line", () => {
    const bad: SeedsBuyerChallenge[] = [
      { ...challenge, nonce: "AAAAAAAAAAAAAAAAAAAAAA\npurpose: login" },
      { ...challenge, challengeId: "short" },
      { ...challenge, offerId: "x&to=evil" },
      { ...challenge, address: "1A1zP1eP5QGefi2DMPTfTL5SLmv7DivfNa" },
      { ...challenge, expires: 1.5 },
    ];
    for (const c of bad) expect(() => seedsBuyerProofMessage(c)).toThrow();
  });
});
