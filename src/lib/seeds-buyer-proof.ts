// Wallet-only sender side of the proposed "no extra Seeds login" purchase.
// Buyers with a verified Honest Money session use their membership instead;
// everyone else proves the full TSD receiving address with a signature made on
// this device over a fresh, single-use Seeds challenge (Bobby, Dec 18 2026).
// Nothing here talks to Seeds, and nothing calls it yet: the receiver does not
// exist and neither side has been audited. Contract and open points:
// docs/seeds-buyer-access-contract.md.
import { HME_SERVICE, WALLET_ORIGIN } from "./hme-config";
import { SEEDS_ORIGIN } from "./seeds-offers";
import { deriveTxcAddress, isValidTxcAddress } from "./wallet";
import { derivePrivateKey } from "./wallet/sign";
import { signTxcMessage, verifyTxcMessage } from "./wallet/txc-message";

/** Stays false until Seeds' receiver and this sender both pass the security audit. */
export const SEEDS_BUYER_ACCESS_ENABLED = false;

export const SEEDS_BUYER_PROOF_HEADER = "Seeds P2P buyer access v1";
export const SEEDS_BUYER_PROOF_PURPOSE = "p2p_buy";
/** Longest lifetime of a challenge this wallet will sign, in seconds. */
export const SEEDS_BUYER_PROOF_MAX_TTL = 300;

const OFFER_UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const CHALLENGE_ID = /^[A-Za-z0-9_-]{16,128}$/;
/** base64url, at least 128 random bits. */
const NONCE = /^[A-Za-z0-9_-]{22,128}$/;

export interface SeedsBuyerChallenge {
  challengeId: string;
  nonce: string;
  /** Unix seconds. */
  expires: number;
  /** The ad the buyer tapped; Seeds binds the challenge to it. */
  offerId: string;
  /** The receiving address Seeds bound the challenge to. */
  address: string;
}

export interface SeedsBuyerProof {
  challengeId: string;
  offerId: string;
  address: string;
  signature: string;
}

/**
 * The exact text that is signed. Seeds rebuilds it from its own stored pending
 * challenge, never from text the browser submits. Every value is checked
 * against a strict pattern first, so no value can add or reorder a line.
 */
export function seedsBuyerProofMessage(c: SeedsBuyerChallenge): string {
  if (!isValidTxcAddress(c.address)) throw new Error("Not a TSD receiving address");
  if (!OFFER_UUID.test(c.offerId)) throw new Error("Unrecognised Seeds listing");
  if (!CHALLENGE_ID.test(c.challengeId) || !NONCE.test(c.nonce)) throw new Error("Unrecognised Seeds challenge");
  if (!Number.isSafeInteger(c.expires) || c.expires <= 0) throw new Error("Unrecognised Seeds challenge");
  return [
    SEEDS_BUYER_PROOF_HEADER,
    `audience: ${SEEDS_ORIGIN}`,
    `app: ${HME_SERVICE}`,
    `origin: ${WALLET_ORIGIN}`,
    `purpose: ${SEEDS_BUYER_PROOF_PURPOSE}`,
    `address: ${c.address}`,
    `offer: ${c.offerId}`,
    `challenge: ${c.challengeId}`,
    `nonce: ${c.nonce}`,
    `expires: ${c.expires}`,
  ].join("\n");
}

/**
 * Signs a Seeds challenge with this wallet's receiving key, on the device. The
 * key and recovery phrase never leave it. Refuses a challenge for another
 * address or another listing than the one tapped, an expired one, and one that
 * lives longer than SEEDS_BUYER_PROOF_MAX_TTL.
 */
export function signSeedsBuyerProof(
  mnemonic: string,
  challenge: SeedsBuyerChallenge,
  tappedOfferId: string,
  nowSeconds: number = Math.floor(Date.now() / 1000),
): SeedsBuyerProof {
  const address = deriveTxcAddress(mnemonic);
  if (challenge.address !== address) throw new Error("This challenge is for a different wallet");
  if (challenge.offerId !== tappedOfferId) throw new Error("This challenge is for a different listing");
  const message = seedsBuyerProofMessage(challenge);
  if (challenge.expires <= nowSeconds) throw new Error("This Seeds challenge has expired");
  if (challenge.expires - nowSeconds > SEEDS_BUYER_PROOF_MAX_TTL) throw new Error("This Seeds challenge lasts too long");
  const signature = signTxcMessage(derivePrivateKey(mnemonic), message);
  if (!verifyTxcMessage(address, message, signature)) throw new Error("The wallet could not verify its own signature");
  return { challengeId: challenge.challengeId, offerId: challenge.offerId, address, signature };
}
