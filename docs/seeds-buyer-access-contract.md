# Cannabis Coins → Seeds: buyer access by Honest Money membership or wallet address — proposed sender contract

Date: 2026-12-18 UTC. Reply to `Seeds-Cannabis-Coins-P2P-Handoff-2026-12-18.md` (Seeds preparation `f5456a2`).
Status: **proposal, switched off.** Nothing on Cannabis Coins calls Seeds differently than before. Endpoint names below are suggestions for Seeds to confirm or rename; none is assumed to exist.

## Owner decision

Bobby first proposed using the wallet ID as identity, then chose **“Members use Honest Money”** on Dec 18 2026. The agreed model has two identity paths and no separate Seeds login:

- **A buyer with a verified Honest Money session on Cannabis Coins is identified by their permanent Honest Money member UUID**, passed to Seeds through Honest Money's approved, remotely verified handoff.
- **Everyone else is identified by the wallet's full TSD receiving address** (TXC P2PKH, `m/44'/696969'/0'/0/0`), proven by a signature made on the device. Wallet-only buyers are not forced to join Honest Money.
- The six-character “Wallet ID” shown on the wallet home is characters 2–7 of that address. It is a display label only: too short to be unique and trivially typed by anyone. It must never be accepted as identity.
- Membership and wallet proof are alternative buyer identities, not proof of app attribution and not authority to spend. Seeds still shows the complete receiving address and requires buyer confirmation before payment.

The Honest Money `cann` → `seeds` pair, a P2P purpose, the callback registration and the required permissions are **not yet approved**. The member path cannot be switched on until Honest Money confirms them.

## What Cannabis Coins has built

Only the wallet-only path has sender code: `src/lib/seeds-buyer-proof.ts`, pure and unit-tested, no network, not called from any screen:

- `SEEDS_BUYER_ACCESS_ENABLED = false`.
- `seedsBuyerProofMessage(challenge)` — the exact signed text.
- `signSeedsBuyerProof(mnemonic, challenge, tappedOfferId, now)` — signs on-device with the receiving key; refuses a challenge for another address, another listing than the one tapped, an expired one, or one living longer than 300 s; verifies its own signature before returning.

**The Honest Money member path is not built.** No screen chooses a path yet. When wired, the verified app session—not a browser-supplied member ID, email or lane flag—decides whether the member path is available.

## Path A — Honest Money member (proposed, not built)

Honest Money's current public API instructions were checked on Dec 18 2026. The handoff proves identity only; it does not create a Seeds session by itself or grant spending authority.

1. **Pending state.** Cannabis Coins' server asks Seeds to create a pending buyer-access request, suggested as `POST https://seeds.honest.money/api/public/p2p/buyer-access-state`, with `{ app: "cann", offer, address }`. Seeds runs its normal offer/seller checks, stores the offer and receiving address, and returns a fresh random `state` (16–128 characters from letters, digits, `-` or `_`) and expiry. No trade or reservation exists yet.
2. **Member approval.** Cannabis Coins sends the member's browser to:

   ```text
   https://honest.money/handoff?to=seeds&purpose=<approved-p2p-purpose>&state=<state>&return_to=https%3A%2F%2Fcannabiscoins.com%2Fget-tsd
   ```

   Proposed exact callback: `https://cannabiscoins.com/get-tsd`. Honest Money must register that exact host and path before it can be used. `p2p_buy` is a suggested purpose only, not an approved one. The member signs in if needed and taps Approve; an existing Honest Money session may be reused.
3. **Return.** Honest Money returns to the callback with `#hm_handoff=<ticket>` in the URL fragment. Browser code reads the fragment and submits only `{ state, ticket }` in a request body to Seeds, suggested as `POST https://seeds.honest.money/p2p/buyer-access`. The ticket never goes in a query string. Seeds uses the offer and address already stored under `state`, not replacements submitted by the browser.
4. **Remote verification.** Seeds calls `POST https://honest.money/api/public/hub/handoff/verify` with its own site credential, `X-HME-Site: seeds`, and `{ ticket, purpose: <approved-p2p-purpose> }`. Seeds must require the expected issuer `https://honest.money`, requester `cann`, audience `seeds`, purpose, expiry and the exact pending `state`; reject replay and inactive/revoked identities. Verification consumes the ticket, so Seeds makes it the last check before committing access. Never verify the handoff signature locally and never share the two sites' credentials.
5. **Member identity and scope.** Seeds maps `member.id` as the permanent Honest Money member UUID, with a unique account binding. Email is contact data only: never merge accounts or move trade history by email. Seeds then sets its own `HttpOnly; Secure; SameSite=Lax` buyer-access cookie and redirects `303` to the trade. Access is limited to that member's own P2P trades, messages, receipts, payment marking and disputes; it grants no wallet spending rights.

An existing Seeds account keeps its existing ownership checks. A wallet-only trade is not automatically merged into a member account later, even when the email or receiving address matches; conflicts need an explicit reviewed linking flow.

## Path B — Wallet-only buyer (sender prepared, switched off)

### Signed text (v1)

UTF-8, lines joined with a single `\n`, no trailing newline, this order:

```text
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

### Proposed flow

1. Buyer, wallet unlocked and without a verified Honest Money member session, taps **Buy on Seeds** on `/get-tsd`.
2. **Challenge.** Cannabis Coins' server asks Seeds: `POST https://seeds.honest.money/api/public/p2p/buyer-challenge` with `{ app: "cann", address, offer }`. Seeds runs its normal offer/seller checks, stores a pending record bound to that address and offer, and returns `{ challenge, nonce, expires }` (suggested lifetime 120 s). No trade or reservation is created yet.
3. **Sign.** The wallet rebuilds the text from the listing the buyer tapped and its own address, and signs it on the device.
4. **Deliver.** The wallet page submits a top-level form `POST https://seeds.honest.money/p2p/buyer-access` (new tab, `application/x-www-form-urlencoded`) with `challenge`, `address`, `offer`, `signature`. Nothing identifying is placed in a URL.
5. **Verify (Seeds).** Look up the pending record by `challenge`; rebuild the text from the **stored** address, offer, nonce and expiry — never from submitted text; require unused and unexpired; verify the signature against the stored address; mark the challenge used in the same database transaction. Then set Seeds' own `HttpOnly; Secure; SameSite=Lax` cookie and `303` to the trade page.
6. **Scope (Seeds).** That cookie is buyer-only access for that one address: open, read, message, mark paid and dispute only trades whose delivery address is that address. It never signs into, reads or merges with an existing Seeds or Honest Money account, even one that lists the same address.

## Rules shared by both paths

Seller approval, buyer rules, available-funds checks, reservations, the full “Coins go to” address with buyer confirmation, and the seller's existing approved release path stay exactly as they are. Failure leaves no partial trade or unintended reservation. Reload and return-to-trade must work without a reusable credential in a query string.

### Verified app attribution (separate from buyer identity)

Both proposals name `app: cann`, but the member handoff proves the member and the wallet signature proves the wallet key holder; neither proves which app initiated the purchase. To attribute a trade to Cannabis Coins, the initial pending-state/challenge call should be HMAC-signed server-to-server with a credential Seeds issues to this app alone (not an HME site key, not shared between sites). Until that credential exists, Seeds should keep treating `app` as an unverified claim.

## Open points for Honest Money, Seeds and the auditor

1. **Member handoff approval.** Confirm the `cann` → `seeds` pair and P2P purpose; grant `handoff:issue` to `cann` and `handoff:verify` to `seeds`; register `https://cannabiscoins.com/get-tsd` as the exact callback. None is confirmed today.
2. **Planted wallet session.** Anyone can send a victim's browser a valid wallet proof for the *attacker's* address (wallet step 4 is a cross-site POST). The victim would then be in a buyer session whose coins go to the attacker. Defences to agree: Seeds keeps showing the complete delivery address and requiring confirmation before payment; Seeds refuses wallet step 4 unless `Origin` is `https://cannabiscoins.com`; the wallet keeps telling buyers to match the address. Is that enough, or should wallet step 2 also set a short-lived Seeds cookie that step 4 must match?
3. **Fingerprint prompt.** No funds move, so the wallet does not plan to ask for Face ID/fingerprint before signing the wallet-only proof. Auditor to confirm.
4. **Pending-request privacy.** The initial server call sends the buyer's address and listing to Seeds before the tap completes delivery. Both are already sent today in the link on tap; confirm this is acceptable.
5. **Return visits.** A wallet-only buyer repeats the challenge/signature steps; a member may reuse an existing Honest Money session but still needs a fresh handoff. Seeds decides its own buyer-cookie lifetime. Neither path silently merges identities or trades.
6. **Legacy address.** Wallets created before the path change also hold an older address. The wallet-only contract uses only the current receiving address.
7. **Existing-account conflicts.** Seeds must preserve existing HME UUID bindings and refuse email or wallet-address conflicts for review rather than merging accounts automatically.

## Tests the wallet side already passes

Exact signed text; only the wallet's own address verifies; altered listing, challenge, nonce or expiry does not verify; challenge for another wallet or another listing refused; expired and over-long challenges refused; values that could add or change a signed line refused; switch is off.

## Tests required before the member path can ship

Wrong requester, issuer, audience, purpose, state or expired/replayed handoff refused; revoked partner and inactive member refused; one member cannot open another member's trade; email conflicts do not merge accounts; wallet-only buyers are not forced to join Honest Money; one wallet proof cannot access an existing member account; altered offer/address/state refused; full destination confirmation, reservations and seller release unchanged; failure leaves no partial trade or reservation.

## Not done

No screen change, no member-handoff code, no call to Seeds, no new secret, no database change. Real wiring waits for Honest Money's pair/purpose/permissions/callback approval, Seeds' confirmed endpoints, the separate partner credential, and auditor clearance on both sides.
