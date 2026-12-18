# Cannabis Coins → Seeds: buyer access by wallet address — proposed sender contract

Date: 2026-12-18 UTC. Reply to `Seeds-Cannabis-Coins-P2P-Handoff-2026-12-18.md` (Seeds preparation `f5456a2`).
Status: **proposal, switched off.** Nothing on Cannabis Coins calls Seeds differently than before. Endpoint names below are suggestions for Seeds to confirm or rename; none is assumed to exist.

## Owner decision

Bobby, Dec 18 2026: "i'm thinking use the wallet ID as the identity." The buyer is identified by the wallet, not by a Seeds login and not by an Honest Money account.

- **Identity = the wallet's full TSD receiving address** (TXC P2PKH, `m/44'/696969'/0'/0/0`), proven by a signature made on the device.
- The six-character "Wallet ID" shown on the wallet home is characters 2–7 of that address. It is a display label only: too short to be unique and trivially typed by anyone. It must never be accepted as identity.
- Assumed until Bobby says otherwise: one path for every buyer. The HME handoff route in the Seeds note (cann→seeds pair, P2P purpose) is not needed for this and is not requested.

## What Cannabis Coins has built (commit in the audit note)

`src/lib/seeds-buyer-proof.ts`, pure and unit-tested, no network, not called from any screen:

- `SEEDS_BUYER_ACCESS_ENABLED = false`.
- `seedsBuyerProofMessage(challenge)` — the exact signed text.
- `signSeedsBuyerProof(mnemonic, challenge, tappedOfferId, now)` — signs on-device with the receiving key; refuses a challenge for another address, another listing than the one tapped, an expired one, or one living longer than 300 s; verifies its own signature before returning.

## Signed text (v1)

UTF-8, lines joined with a single `\n`, no trailing newline, this order:

```
Seeds P2P buyer access v1
audience: https://seeds.honest.money
app: cann
origin: https://cannabiscoins.com
purpose: p2p_buy
address: <TSD receiving address>
offer: <offer UUID, lowercase>
challenge: <challenge id>
nonce: <nonce>
expires: <unix seconds>
```

Signature: TEXITcoin signed-message format — prefix `"\x1aTEXITcoin Signed Message:\n"`, varint length, double SHA-256, compact recoverable secp256k1 signature (low-S, compressed-key flag), base64. Verify by recovering the key and comparing its P2PKH address (version byte `0x42`) to `address`.

Value patterns the wallet enforces before signing: offer `^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$`; challenge `^[A-Za-z0-9_-]{16,128}$`; nonce `^[A-Za-z0-9_-]{22,128}$` (≥128 random bits, base64url); expires a positive integer, in the future, at most 300 s ahead.

The header line and the signed-message prefix keep this text from being mistaken for a transaction or for any other message this wallet signs (`cp-card|…`, reward claims, ecosystem links).

## Proposed flow

1. Buyer, wallet unlocked, taps **Buy on Seeds** on `/get-tsd`.
2. **Challenge.** Cannabis Coins' server asks Seeds: `POST https://seeds.honest.money/api/public/p2p/buyer-challenge` with `{ app: "cann", address, offer }`. Seeds runs its normal offer/seller checks, stores a pending record bound to that address and offer, and returns `{ challenge, nonce, expires }` (suggested lifetime 120 s). No trade or reservation is created yet.
3. **Sign.** The wallet rebuilds the text from the listing the buyer tapped and its own address, and signs it on the device.
4. **Deliver.** The wallet page submits a top-level form `POST https://seeds.honest.money/p2p/buyer-access` (new tab, `application/x-www-form-urlencoded`) with `challenge`, `address`, `offer`, `signature`. Nothing identifying is placed in a URL.
5. **Verify (Seeds).** Look up the pending record by `challenge`; rebuild the text from the **stored** address, offer, nonce and expiry — never from submitted text; require unused and unexpired; verify the signature against the stored address; mark the challenge used in the same database transaction. Then set Seeds' own `HttpOnly; Secure; SameSite=Lax` cookie and `303` to the trade page.
6. **Scope (Seeds).** That cookie is a buyer-only access for that one address: open, read, message, mark paid and dispute only trades whose delivery address is that address. It never signs into, reads or merges with an existing Seeds or Honest Money account, even one that lists the same address.

Seller approval, reservations, the full "Coins go to" address with buyer confirmation, and the seller's release path stay exactly as they are.

## Verified app attribution (separate from buyer identity)

The signed text names `app: cann`, but the buyer's key signs it, so it proves the buyer, not the app. To attribute a trade to Cannabis Coins, step 2 should be HMAC-signed server-to-server with a credential Seeds issues to this app alone (not an HME site key, not shared between sites). Until that credential exists, Seeds should keep treating `app` as an unverified claim.

## Open points for Seeds and the auditor

1. **Planted session.** Anyone can send a victim's browser a valid proof for the *attacker's* address (step 4 is a cross-site POST). The victim would then be in a buyer session whose coins go to the attacker. Defences to agree: Seeds keeps showing the complete delivery address and requiring confirmation before payment; Seeds refuses step 4 unless `Origin` is `https://cannabiscoins.com`; the wallet keeps telling buyers to match the address. Is that enough, or should step 2 also set a short-lived Seeds cookie that step 4 must match?
2. **Fingerprint prompt.** No funds move, so the wallet does not plan to ask for Face ID/fingerprint before signing this proof. Auditor to confirm.
3. **Challenge call from our server.** It sends the buyer's address and listing to Seeds before the tap completes delivery. Both are already sent today in the link on tap; confirm this is acceptable.
4. **Return visits.** A buyer coming back from the wallet repeats steps 2–5 (cheap, silent). Seeds decides its own cookie lifetime.
5. **Legacy address.** Wallets created before the path change also hold an older address. This contract uses only the current receiving address.

## Tests the wallet side already passes

Exact signed text; only the wallet's own address verifies; altered listing, challenge, nonce or expiry does not verify; challenge for another wallet or another listing refused; expired and over-long challenges refused; values that could add or change a signed line refused; switch is off.

## Not done

No screen change, no call to Seeds, no new secret, no database change. Real wiring waits for Seeds' confirmed endpoints, the partner credential, and auditor clearance on both sides.
