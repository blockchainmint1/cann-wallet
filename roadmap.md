# Roadmap
## Seeds seller presence display (Dec 18 2026, 23:48 UTC)
- [x] Show “✓ Online” only for sellers Seeds marks online; otherwise no status label or warning. Keep listing availability, order and existing Buy on Seeds buttons unchanged.
- [x] Phone (393×852) and desktop (1280×1800) controlled checks retained both online and offline listings and verified the label and separators.
- [x] Auditor handoff and feature guide v45 prepared; 449 tests pass and build OK. Code commit `4c8b7ca`; not published pending independent review.
## Approved Seeds publication and auditor handoff (Dec 18 2026, 23:29 UTC)
- [x] Bobby approved publishing the auditor-cleared, switched-off buyer code; publication requested for `5461fea`. No buyer access is enabled.
- [x] Bobby approved updating the Seeds handoff: both-path origin checks, member state binding and immediate ticket cleanup, atomic challenge consumption, and the request-limit infrastructure gap are recorded. Paperwork only; revision `8743969`, v3 auditor attachment prepared.
- [x] Published site and publication settings both confirm `5461fea18e53ca50742c9a6a0e9828ab4dbc96b2` on Dec 18 at 23:30 UTC. Buyer access remains switched off; the later documentation-only revision was not published.
## Seeds buying without a Seeds login (Dec 18 2026)
- [x] Bobby: "i'm thinking use the wallet ID as the identity." Sender side prepared: on-device signed proof of the wallet's receiving address over a single-use Seeds challenge, with 7 tests; switched off and not wired to any screen. Contract for Seeds in `docs/seeds-buyer-access-contract.md`.
- [ ] Waits on Seeds: confirm or rename the two proposed endpoints, build the receiver, issue this app its own partner credential.
- [ ] Waits on the auditor: review the contract (planted-session point first) and both sides before anything is switched on; then one small real purchase with Bobby's approval.
- [x] Bobby chose Honest Money membership for verified members, wallet proof for everyone else.

## Installed app name (Dec 18 2026)
- [x] Bobby: "the installed app name is CannaCoins - can you make it Cannabis Coins ?" The Home Screen label now reads "Cannabis Coins" in both the Android manifest short name and the iOS page title, with two new tests. 442 tests across 58 files pass; the running site serves the new name in /manifest.json and the page head. Preview only, commit `542ee12a2dd48755a76205e4e1bdd5bfebbaafb1`.
- [ ] An icon already installed keeps the old label until it is removed and the site is added to the Home Screen again.
- [ ] Offered, not built: `public/offline.html` still says "POP Wallet" in its title and body — leftover branding from the source wallet.

## Fun Seeds seller-list wait (Dec 18 2026)
- [x] Bobby asked for a fun animation with a few rotating weed quotes while Seeds answers. Built a TSD coin-and-sprout garden with four short sourced Willie Nelson/Bob Marley quotes, a visible Pause/Play control, no automatic rotation for reduced-motion visitors, and the plain notice that Seeds can take up to 20 seconds.
- [x] Controlled phone (393×852) and desktop (1280×1800) browser checks: first quote and animation visible, rotation occurs, Pause stops it, Play returns, reduced motion starts still, and a failed read reaches the existing Try again fallback. All 440 tests across 58 files pass.
- [ ] Previous Seeds timeout/retry change `153bdbb` is auditor-cleared; the new loading presentation is preview-only until its own review and publication.

## iPhone install keeps the wallet (Dec 16 2026)
- [x] Read code and HME Wallet: saved wallets use origin-local browser storage. Safari-to-icon separation explains first-install setup, but does NOT establish the cause of Bobby's repeated-reopening report.
- [x] Ask the browser to keep the saved wallet (durable storage request on load with a wallet, on unlock and on create); iPhone Safari setup now says "add the icon first" with install steps. 427 tests pass; checked as an iPhone at 393×852. Preview only, awaits auditor.
- [x] Wider check of every place a saved wallet could be lost: setup and restore now refuse to write over a wallet already saved (password change excepted), and a damaged saved wallet shows the unlock screen instead of fresh setup. Read and found fine: wallet page, homepage button, Settings, POP, Get TSD, Tap to Pay pages, both confirmed "remove wallet" actions, the update-reload step and the offline page. 430 tests across 57 files pass.
- [x] Bobby confirmed it starts over every time he opens the icon, not just the first installation.
- [x] Three page-close/reopen cycles retained a disposable encrypted vault and showed Unlock in Chromium with iPhone user agent and standalone flag. This does not test actual iOS storage or phone process termination.
- [x] Bobby confirmed the reopened screen is Create or restore, after completing setup inside the icon itself. First-install Safari/icon separation does not explain this report.
- [ ] Repeated data loss remains unresolved; needs independent review and a real-iPhone check of the safeguard. Do not claim the earlier durability request fixes it.
- [ ] Optional, needs auditor design first: a one-tap "move my wallet into the icon" transfer.

## TSD-only Send and repeat payments (Dec 16 2026)
- [x] Bobby reports real P2P, TSD sending, Bridge delivery/USDC deposits, and live balance updates working. These are owner-reported tests, not independently repeated here. Rewards and starter coin gift remain for Bobby to test; real card acceptance and NectarPay timestamp remain open.
- [x] Remove the TXC payment choice; reject TXC requests instead of converting them to TSD. TXC still covers fees.
- [x] Clear completed receipts and payment fields on Done, close, and fresh open.
- [x] Two consecutive locally signed, simulated TSD payments, Done → Send, and Close → Send pass at 393×852 and 1280×1800; no real broadcast. All 424 tests across 55 files pass. Feature guide v35 and auditor handoff prepared. No publication without independent audit.
- [x] Bobby confirmed he made the earlier 04:08 publication. New Send-only changes are preview-only.

## Incoming TSD waiting for confirmation (Dec 16 2026)
- [x] Show unconfirmed incoming TSD near the wallet balance as a calm “TSD on the way” notice with the amount and a clear explanation; keep it separate from spendable balance so a P2P wait does not scare buyers. This directly covers Bobby's report that history says received but the top balance has not updated.
- [x] Use the explorer's existing combined mempool/confirmed activity; refresh quietly every 30 seconds while visible (15 seconds while pending) and when returning to the wallet, so a confirmed receipt and the top balance cannot remain stale after a refresh race. The separate `/txs/mempool` path was checked and is not supported by this explorer, so it is not used.
- [x] 417 tests across 54 files pass; controlled phone and desktop checks show +25 TSD pending with available balance 0.00, then automatic removal of the notice and balance 25.00 after confirmation. Feature guide v33 and auditor handoff prepared. Not published pending independent review.

## CannabisCoins Wallet remix (Dec 15)
- [x] Owner chose the name CannabisCoins Wallet; cannabis look applied (colors, type, leaf logo, app icons, homepage, visible name across screens and emails). Payment, signing and Give logic untouched.
- [x] Get TSD page (/get-tsd) and menu tab: USDC address entry plus Seeds TSD sellers list (display only, falls back to a link to Seeds). 404 tests across 52 files pass; phone and desktop checked.
- [x] Seeds list fix was closed by the auditor; Bobby reports a real P2P purchase working Dec 16. No claim that a waiting-payment banner was observed in that real test.
- [x] Bobby reports TSD Bridge and real USDC deposits working Dec 16. The signed partner identity is `cannabiscoins`. This acceptance is owner-reported; not repeated by the agent. Written partner limits/shared-wallet policy remain separate follow-ups.
- [x] Outside audit (Dec 16): replay gap closed (envelopeKey), card PIN tries claimed before checking and PINs mixed with the server secret, native build pieces removed, tidy-ups and plain card-payment failures done. Auditor closed the code-side audit at `da4cbab`; 412 tests across 54 files pass on both sides.
- [x] Auditor: live database evidence accepted for `nfc_wallet_telegram`, `game_plays` and all three reward-ledger protections. Full schema reference delivered Dec 16 for comparison with recovered migrations.
- [ ] NectarPay: add a timestamp to the signed rewards-program notice so an old notice cannot be replayed; then enforce it here.
- [x] Web address confirmed by Bobby: https://cannabiscoins.com responds. Preview code now uses it for the wallet origin, card and affiliate links, install link, Bridge and checkout returns, exact-host cause scanning, sitemap/robots and email website links. 405 tests pass; phone homepage/sitemap/robots checked.
- [x] Honest Money site code is lowercase `cann` (Honest Money matches the code exactly; `CANN` was refused with 401). Read-only signed trusted-site request now accepted and signature verified. Old np-give tickets are rejected.
- [ ] Real Honest Money member sign-in, backup and affiliate round trips on cannabiscoins.com are still untested.
- [ ] Honest Money registry entry for cannabiscoins.com, including delegate for Seeds pockets if approved, still needs confirmation.
- [ ] Owner decision: rework giving into a "preferred shopper" route (merchants pay for promotion and we take a cut) or a give-back-to-community requirement. Plumbing untouched until chosen; any split change needs the auditor first.
- [ ] Still to rename: README, terms/privacy/manifesto wording about giving and events, llms.txt, Google site verification tag, Telegram bot wording; Maps, Search Console and Telegram connections were declined at remix.
- [ ] Starter TXC gift: this remix has its own new company wallet key; unfunded and untested here.
- [x] Recovered shopper, merchant and history content from the earlier site as /shoppers, /for-merchants and /about (CAN replaced by TSD; unconfirmed redemption and coin claims removed).
- [ ] Owner to confirm the NectarPay merchant claims and sign-up link on /for-merchants.
- [ ] Independent auditor review before publishing this round. cannabiscoins.com already serves the previous release; these domain/site-code edits are preview-only until cleared.
## Repeated TSD activity (Dec 12)
- [x] Read both screenshots: the same shortened +10 TSD ID appears twice; the full ID and receiving address are still unknown, so the specific network credit cannot be confirmed.
- [x] Trace the display: current and legacy address histories were concatenated without removing repeated full transaction IDs; balances use separate network reads.
- [x] Add display-only full-ID de-duplication, retaining distinct IDs and token rows without adding amounts. No payment or balance changes.
- [x] 372 tests across 46 files pass; build OK. Phone (390×844) and desktop (1280×1800) browser checks with controlled duplicate current/legacy activity show one +10 TSD row. Feature guide v24 and auditor handoff prepared.
- [x] Auditor cleared `a31c329` (review 18) and named the deeper cause; the owner chose to fix attribution before publishing.
- [x] History credits a simple or type 55 send only to the address Omni credits; a transaction paying both wallet addresses shows the sum. 381 tests across 47 files pass; rule matches 17 real transactions on the public explorer. Commit `bcd003828e0b507eb41ab14995177708037f64b8`, guide v25, auditor file prepared.
- [x] Auditor cleared `bcd0038` (review 19): the one-sender-output rule matches Omni Core and the TEXITcoin node. Publish requested Dec 12 from `58822ff` (notes only on top of `bcd0038`).
- [x] Chad reported on the live site (Dec 12) that the repeated activity row is gone.
- [ ] Optional, not started: show a payment whose only output is the sender as a send to self (node parity); needs the owner's yes and a fresh review. The screenshot's +10 payment still needs its full transaction ID or Receive address.
## Open USDC address top-ups to everyone (Dec 12)
- [x] The owner asked to clear the USDC address for every wallet. Auditor condition 1 built: a saved address is confirmed with TSD again at least once a day before it is shown; a different address or a "not receiving" answer pauses the wallet and shows "Don't send funds"; an unanswered check shows no address and changes nothing.
- [x] Auditor condition 2 built: a matching daily check refreshes minimum, maximum, fee and networks; the address, owner and creation time still cannot change.
- [x] Auditor notes done: pause reasons reach the screen with no retry button; addresses show with standard capitals; operations runbook written; live privilege listing captured.
- [x] 358 safety tests across 45 files pass; paused and confirmed screens checked at phone and desktop width with controlled replies. A real daily check against TSD has not been run (needs an unlocked approved wallet).
- [x] The owner asked for the TSD Bridge acceptance package: request written for TSD to answer in writing (open registration, rate-limit numbers, repeat-registration behaviour, pause replies).
- [ ] Auditor condition 3: TSD's written acceptance of open registration and its rate-limit numbers. Waits on TSD Bridge.
- [ ] Lift the approved list: only after the auditor clears this change and TSD's answer; a daily ceiling on brand-new addresses is set from TSD's numbers at that point. Until then the list stays in force.
- [ ] Owner: send the auditor the Base transaction hash for the 22 USDC and the TXC transaction that credited 22 TSD.
## TSD connection approval and pilot (Dec 9)
- [x] Dec 10: auditor cleared the password visibility change (`a69737f`, tree `ac97737`) to publish. Open browser check, not blocking: iPhone with 1Password, no form-history save while the password is revealed.
- [x] Dec 10 answers to the auditor: the address in the Bridge customer row is the owner-key address (ends HvBnc), not the home receiving address; the owner's first one-tap ran Dec 9 23:54 UTC before any rolled-back SQL exercise on TSD, and succeeded: wallet's own receiving address (ends E3WQo) bound, Bridge bank account created, landing rail `base`, no failed-check flag. No money sent.
- [ ] Correction owed to the owner: the agent's Dec 9 warning that E3WQo was "not the approved wallet" was wrong; HvBnc (owner key) and E3WQo (receiving) belong to the same wallet. Told Dec 10.
- [ ] Still closed: Gate 2 (any money) until TSD items 7-10 and Bridge's written position. TSD chat owes: exact text/author of its "auditor acceptance" record and the diff `26d3a8a`..`4d025d2ec094`, the five Gate 1 evidence items, and the rolled-back SQL output (still useful after the tap). Bridge: fate of the second active customer in the owner's name.
- Notes rule (auditor, Dec 10): this repository is public; write wallet addresses in truncated form only.
- [x] Dec 9 23:51 UTC: Bobby confirmed the new wallet is his and approved replacing his old link. Moved the same approved personal Bridge customer from wallet ending XtCsUo to the wallet whose owner-key address ends HvBnc, conditional on no existing bank account/delivery/receiving binding or conflicting link. Read-back: one new-wallet link, zero old-wallet links, one link for the customer, zero bank accounts and zero receiving bindings. No duplicate customer, TSD registration or money movement.
- [x] Dec 9 late-evening check: TSD snapshot `f9cc5300` claims auditor acceptance (CORRECTION Dec 10: the auditor states no such acceptance was given; TSD side stays conditional, not cleared) and Bobby's publication of `4d025d2ec094` at 22:43 UTC; a fresh authenticated nonce request here returned HTTP 200 with a nonce. Earlier disabled-gate notes below are historical, not current readiness.
- [ ] Dec 9 23:45 UTC TSD requests owner-signed registration for that fresh wallet, followed by its five registration checks; Bridge customer linkage is verified, next step is Bobby reopening Bridge Topup and tapping Get my bank details in his unlocked wallet. No wallet signature or money transfer may be fabricated; capture displayed addresses, terms and minimum only after a successful approved run. A bank deposit still requires separate Bridge hosted-destination clearance and owner approval.
- [x] Prepare the two-sided auditor sign-off checklist for TSD receive-only reference 26d3a8a and wallet 9ed2c773; legacy connections stay unchanged and the new route refuses them.
- [ ] Independent auditor: clear the exact release candidates and receiving-account database/custody/processing evidence before activation; current TSD snapshot is later than the reference version.
- [ ] After clearance: securely save the matching new np-give shared password on both sides and coordinate approved-version activation; blocked on auditor and TSD release owner.
- [x] Dec 9 19:35 UTC: published site confirmed on ce1e7c6 (after 0d15438, so no retired pop-wallet panel); third signed nonce check still 401 partner_auth; saved password is 32+ chars with no stray spaces.
- [x] Dec 9 21:13 UTC: signed nonce request returned 503 partner_disabled, so the shared password matches (TSD authenticates before its gate); TSD gate still off.
- [ ] TSD side conditional after auditor review of 26d3a8a: TSD owes rolled-back SQL output, route files, user_accounts definition, clean test run and activation diff (Gate 1); enumeration rules, custody/issuer statement and helper sources (Gate 2). Request sent via owner.
- [ ] Fresh-wallet small deposit acceptance: confirm pilot access, Bridge pay-in/customer eligibility, permitted TSD destination and actual fees/limits, then agree the amount and obtain transfer approval; blocked on service confirmations and owner action.
## Bridge audit fixes (Dec 9)
- [x] Accepted and done: M2 (pay-in approval + restricted), L7 (retry keys), H1 (withhold on change, no re-point), M4 (single-use requests), L5/L6/N3 (exact hosts), N1 (return address asked of Bridge), N2 (no navigating away), M3 (approved wallets + daily cap of 25).
- [ ] Owner: ask Bridge whether delivering USDC to TSD's address is allowed and whether travel-rule details are needed (L10); Bridge's fee and whether NectarGIVE takes one (L9); TSD's written word that landing addresses never change.
- [ ] Owner: name the wallets to approve for the pilot, and confirm the daily ceiling (25 is a placeholder).
- [ ] Not verified live: Bridge's return to the wallet after the identity check (N1) — needs a real identity run.
## Seamless Bridge-to-wallet delivery (Dec 9)
- [x] Return to the wallet after Bridge's identity check: return address added to the identity link (own /bridge-return page only), wallet closes the check window and refreshes; opener link to the identity site is cut.
- [x] Wallet side of TSD's receiving-only contract (handoff 183d585) built and kept inert: one-tap "Get my bank details", strict reply checks, permanent wallet binding; 7 new tests.
- [ ] Switch it on: needs TSD Bridge to finish and enable its side (answers 401 today), the shared np-give credential saved as TSD_PARTNER_SECRET, TSD to confirm the exact shape of `networks`, then a real identity → bank → USDC → TSD test the owner approves. Popup fallback stays until then.
- [ ] Remove the honest.money/TSD popup from bank top-ups: needs TSD Bridge to offer a permanent USDC landing address for a wallet-signed TSD address (request written: nectargive-tsd-seamless-delivery-request.md). Wallet side waits on that contract and the shared partner secret.
- [ ] The owner's Bridge account: identity active; Bridge still lists bank pay-in as pending on its side. Recheck before a live deposit test.
## Direct Bridge Topup entry (Dec 9)
- [x] The owner requested fast, accessible, easy top-ups: remove the irrelevant stablecoin guides and legacy readiness notice from the bank path; retain mandatory verification and receiving-address checks.
- [x] Separate Bridge Topup from stablecoin guides; show Bridge terms/identity first, request verified TSD receiving connection only after Bridge verification. Keep saved bank instructions hidden without a matching verified connection.
- [x] Direct entry verified with unlocked unfunded wallet on phone and desktop: real new-customer status read, Bridge terms visible, zero stablecoin provider buttons or TSD popup; 286 wallet tests pass, build OK; audit handoff prepared.
- [ ] Live identity/bank/settlement acceptance and publication require the owner's own approvals and independent audit; no funds test authorized.
## Homepage tile imagery (Dec 9)
- [x] The owner asked for the Find your cause tile to show a youth group raising money: replaced the food-pantry picture with a little league team at a bake-sale fundraiser.
- [x] Replace the two icon panels and repeated gathering picture with separate content-matched local-shop, cause-volunteer and community-gathering images; uploaded screenshot confirms the three Life together tiles.
- [x] All three images load at phone (393px) and desktop (1081px) widths; crops inspected, no horizontal overflow or browser errors, build OK; review handoff prepared. Publication requires independent audit approval.
## iPhone installed-app startup (Dec 6)
- [x] Diagnosed every installed-icon tap opening `/`: manifest now starts at `/wallet`; a one-time standalone-launch redirect covers existing icons without trapping in-app homepage links. Vault locking and payment checks unchanged.
- [x] Nine launch regressions and full 283-test suite pass; iPhone-sized standalone/browser flows verified without errors; feature guide and independent-audit handoff prepared.
- [ ] The owner's physical-iPhone check of the existing icon and publication — requires independent auditor approval and publication first; no real-device test claimed.
## POP reward delivery (Nov 26)
- [x] $8 purchase verified: 8 POP minted and confirmed on-chain (block 388255) to the wallet address; the "1 POP" on screen belonged to an earlier small sale.
- [x] Found a stranded reward: the 1 POP was left pending with no transaction written, while its sale already read "awarded" — so the 10-minute timer never revisited it.
- [x] Added a recovery sweep to the same timer (10-minute guard, conditional flip so a live mint always wins, sale re-opened for re-claim) with 5 regression tests; 274/274 tests pass, typecheck clean, build OK.
- [x] Recovery sweep ran at 03:11 UTC and minted the stranded 1 POP (read back on-chain to the wallet address); award row now sent, sale reads awarded.
- [ ] Publication awaits independent auditor approval; no code is live yet.
## Give split regression (Nov 26)
- [x] Diagnose screenshots ($0.22) and signed settled sale ($0.33): below existing $0.50 minimum at 10% discount; previous $1.11 transaction split $1.01 / $0.08 / $0.02. Preserve speed, settings and settled records.
- [x] Add under-minimum explanation to payment review and Give page; regression tests, phone layout check and auditor handoff prepared.
- [ ] Owner phone check of the new review explanation and publication — needs the owner's next checkout and independent auditor approval; no funds sent by assistant.
## Give checkout and installation (Nov 26)
- [x] Reduce Review → Confirm waits: prefetch/parallel Give reads, nonblocking optional notices and selected-input coin checks; unsigned preparation measured 1,334 → 874 ms without signing or sending.
- [x] Repair shared Install action/fallback; verify Android/iPhone/desktop, unlocked wallet and Settings.
- [x] Diagnose Give payment: cause saved; latest $1.80 payment confirmed as valid three-way type-7 transaction ($1.63 / $0.14 / $0.03); no settled record changed. Both wallet scanners now share verified merchant checkout.
- [x] Run 264 safety tests (36 files), update the feature guide and prepare auditor handoff; do not publish.
- [ ] Owner phone acceptance and publication — requires independent auditor approval and the owner's real Review → Confirm/installation tests; no unpaid QR supplied for full phone timing.
## NFC card readiness (Nov 25)
- [x] Check saved partner authorization with a signed read-only NectarPay lookup: 401 Invalid partner signature; handoff prepared for NectarPay to verify its active entry/matching key.
- [x] Add Android Chrome card URL programming with signed owner/UID check and URL/UID read-back; simulate writer against a real unfunded test card; limits saved/read back and test card retired.
- [x] Check fresh approved Give program-address support; inherited fixed executor remains unchanged and funded Give remains blocked pending coordinated signed invoice/reservation migration.
- [x] Run safety tests (244/244), phone-sized checks and provide auditor handoff. Physical NFC and publication await review/partner acceptance.
## Content-first homepage (Nov 25)
- [x] Adapt CCV's community-first homepage to generic NectarGIVE branding and content.
- [x] Keep wallet setup/unlock/dashboard reachable and preserve payment/navigation entry points.
- [x] Verify phone/desktop homepage and wallet access, including reload/password unlock with an unfunded test wallet; 238 safety tests passed; update feature guide and auditor handoff. Not published pending third-party review.
## NectarGIVE remix setup (Nov 25)
- [x] NFC settings: tables and saved encryption key present; unfunded card linked, settings read back, card shut down and key removed; NectarGIVE Notifications connected and protected receiver registered/checked. No existing card data imported or encryption key rotated.
- [x] NectarPay request isolation: own key saved; every signed outbound request requires explicit partner UUID; removed legacy/default-wallet fallback and credential-derived logging.
- [ ] NectarPay live authorization — partner UUID now saved; signed harmless lookup returns 401 Invalid partner signature. NectarPay must verify active partner entry/matching credentials; no cross-project database access here.
- [x] POP retained by the owner; property #37 confirmed on configured node; dedicated MINTER_WIF saved. No token created, funds moved, or issuer key disclosed.
- [ ] POP reward delivery — needs verified issuer authority/funding, NectarPay partner UUID, and an approved sale test. Schedule tool lists no HTTP jobs; configure audited hourly retry scheduling for this remix after publication.
- [x] Honest Money identity changed to `np-give` across ticket checks, registry, backup, affiliate and activity calls; signed live registry verified (47 sites); affiliate destination now canonical NectarGIVE origin.
- [ ] Real-member HME sign-in/backup/affiliate phone test — requires the owner's member session and confirmed origin/permission settings; registry access alone does not prove it.
- [x] Full safety suite 238/238 passed; mobile 390×844 and desktop card setup verified; auditor and partner handoffs prepared.
- [ ] Funded NFC/Give acceptance and publishing — needs third-party audit, NectarPay partner UUID, real phone tap, wallet Telegram enrollment, and correction/review of inherited fixed program-wallet validation. No funds sent or app published.
- [x] NectarPay progress audit fixes: native Workers `waitUntil` with ALS fallback and missing-hook warning, 5-min server cache for signed invoice merchant addresses (1.5s lookup fallback with `redirect: "manual"`), 3s inline cap with retries offloaded to background, constant-time HMAC signature checks, no-retry on 4xx, 20/min per-IP rate limit on `lookupNectarQr` and `getNectarInvoice`, and feature guide G2 wording updated.
- [ ] NectarPay progress live acceptance: NectarPay has instant scan updates ready in its commit 08d2a78, but its live site still identifies the earlier d79a770 build; NectarPay needs publish, CryptoPOP needs audit approval/publish, then jointly approved normal/Give register tests. No funds sent automatically.
- [x] HME affiliate links: protected UUID-based lookup, wallet-specific invite link and 6 tests; 198-test suite passed
- [ ] HME affiliate live acceptance: HME profile endpoint returns 401 for pop-wallet site key; the owner's wallet account also needs Honest Money SSO sign-in. Requires HME profiles:read approval/key verification; no personal code guessed.
- [x] Directory: Give participants filter, live NectarPay field verification, tests and updated feature guide (3 participants lack full public listings; no API field needed)
- [ ] eGiving: remix the giving experience as its own app (the /give page and its leaderboard link were removed from CryptoPOP on 2026-10-28; the card-tap 90/8/2 split still runs here)
- [x] TSD Bridge: implement receiving-only popup connection, verified wallet signatures, release-gated in-wallet deposit address and progress (54 safety tests; controlled popup flow verified without funds)
- [ ] TSD Bridge: live new/existing-member acceptance (needs TSD publish, approved-origin member sign-in; any funds test requires the owner's separate approval)
- [x] Audit: independently validate transactions locally before signing (32 tests pass)
- [ ] Audit: fully local transaction construction and funded end-to-end send (needs funded test wallet)
- [x] Audit: disable custodial creation/key export and preserve protected historical records
- [ ] Audit: legacy balance reconciliation and ownership-verified migration (135 records; ownership/funds not reconciled)
- [x] Audit: exact-host HME scan/link allowlisting; signed registry verified (35 sites)
- [x] Audit: remove tracking scripts from all wallet pages; memory-only unlocked phrase
- [x] Audit: payment-owner checks, atomic QR consumption, admin-only guest increases, 20-guest ceiling
- [x] Audit: durable check-in entitlements, truthful delivery status, immutable merchant ledger
- [ ] Audit: controlled award retries/wallet attachment (needs ownership and uncertain-broadcast reconciliation)
- [x] Audit: HME issuer/site/nonce checks and stable member-id mapping; handoff documented
- [ ] Audit: real HME sign-in/backup round trip (needs member approval on approved domains)
- [x] Audit: POP/phPOP blocked in send, signing and relay; merchant-dollar rewards remain separate
- [x] Audit: safe smaller privacy fixes, patched native dependencies, CI regression tests
- [ ] Audit: rebuild APK/iOS with native hardening (binary release not made)
- [ ] Audit: automated merchant settlement reconciliation (NectarPay idempotency/status contract needed)
- [ ] Audit: replace unauthenticated blast cron (old caller now rejected; authenticated scheduler needed)
- [x] Audit: public endpoint rate limits (downloads 10/min, link relay 30/min, other public reads 120/min per IP)
- [x] Rewards backend tables + POP manager screen (/admin/rewards)
- [x] Earn store/community rewards after NectarPay TSD payments; wallet balances
- [x] Pay with rewards in wallet (live once NectarPay endpoint exists)
- [x] NectarPay hand-off doc
- [ ] Save NECTARPAY_REWARDS_SECRET (blocked: user doing setup)
- [ ] NectarPay-side build (blocked: other project)
- [ ] On-chain reward tokens per store/market (later; ledger works without it)

## Face ID / fingerprint audit fixes (Nov 16)
- [x] Fail closed: "approval required" flag inside the password-locked wallet; missing/out-of-date Face ID copy asks for password
- [x] Tell the phone's password manager to drop the passkey on password change / wallet removal
- [x] Tighter checks: exact 32-byte secret, byte compare of passkey ID, confirm face/fingerprint (UV) flag
- [x] Clean up half-made passkey on any setup failure
- [x] Face ID for card setting changes (except turning off / lost) and Give cause changes
- [x] Auditor's 3 tests + updated audit brief + code bundle for auditor
- [x] Line-level review (Nov 16): production embedding lock, password change keeps the payment check, phone-app check honours it, 2-min setup timeout, "wallet locked" message, faster prompt hint, credential-bound key; brief v3 + bundle
- [x] Auditor verified all seven fixes in v3 and signed off pending hardware runs
- [x] Auditor follow-ups: v1 passkey record support removed (refused in loadPasskeyRecord, HKDF salt always bound to credId); restore-drops-flag documented in brief 2.4
- [x] Publish requested (Nov 16, 23:28 UTC) — live at https://cryptopop-wallet.lovable.app
- [x] Live-site check after publish: page serves on phone + desktop, production frame-ancestors confirmed in the real header; release feed found reaching two hosts the CSP/CORS refused, fixed to own origin + database only and re-published
- [ ] Owner: real payment on iPhone and Android (incl. iPhone with non-Apple password manager)

## NFC tap-to-pay cards
- [x] /nfc test page: read card (Android Chrome), link, pockets at 1110'/0/N, balances, on/off, fund, lost
- [x] Server card service: encrypted per-card key, PIN, limits ($100/tap, $500/day)
- [x] Telegram approvals over limits (code built; bot webhook pending the owner's OK)
- [x] NectarPay tap → pay endpoint /api/public/card/pay
- [ ] NectarPay builds checkout side + saves NFC_PAY_SECRET
- [x] Publish so the endpoint is live (requested Nov 16)
- [ ] Owner: register 1110' "CryptoPOP NFC cards" in HME path list

## Bridge top-up (Nov 29)
- [x] Built Bridge bank top-ups: terms → hosted ID check → per-user bank details; USDC delivered to the user's verified TSD deposit address (non-custodial).
- [x] Dec 9: approved read-only live check accepted `bridge_api` (HTTP 200); account table exists, zero linked customers/bank accounts. 25 targeted tests passed.
- [x] Restore an initial existing-account connection button: automatic setup does not populate the popup connection needed to display Bridge bank setup.
- [x] All 283 wallet tests pass; iPhone-sized unlocked unfunded wallet displayed the enabled entry and opened the real TSD `/connect` popup without browser errors. No authenticated TSD/Bridge end-to-end acceptance claimed.
- [x] Dec 9 review follow-ups (R2–R4): popup route stops creating bank details once one-tap delivery is configured; TSD nonce needs an existing Bridge account; old `pop-wallet` automatic setup retired.
- [ ] Ask TSD: is the one-tap landing address the same as the popup (member inbox) address for the same wallet?
- [ ] Real member/popup/Bridge ID-check and bank-detail acceptance needs the owner's unlocked wallet and hosted identity approval; no customer created or money sent. Independent audit approval remains required before publication and funded testing.

## Auditor follow-up small fixes (Dec 9)
- [x] Bridge approved-wallet list and used-request log: outside roles revoked
- [x] One-tap button offered to wallets with popup-made bank details
- [x] README lists src/lib/bridge instead of the removed tsd-partner files
- [ ] Waiting on TSD: same landing address on both routes; networks list layout
- [ ] Waiting on Bridge: USDC delivery to TSD address allowed

## Public repository preparation (Dec 9)
- [x] Owner chose to make this repository public as it is: names, a transaction id and an invoice id removed from tracked notes; twelve audit and partner handoffs moved out of the repository to private Files; README corrected (live address, no editor link, ecosystem section).
- [x] MIT license added (owner's choice); copyright holder is NectarPay LLC (owner's answer).
- [x] Auditor's replay check: a test proves a repeated card or Give-cause request is refused, and one real repeated card-list request was refused by the running app.
- [x] Card and Give-cause owner requests are single-use like the Bridge ones; every owner request carries a random tag. Card list, card page and Give page checked on a phone-sized screen with an unfunded test wallet; no failed calls.
- [x] Repository is already public (auditor confirmed by anonymous clone, Dec 9). Auditor's full-history secret scan (2,086 commits, three passes) found no private credential; only browser/publishable keys.
- [ ] Now that it is public: tell NectarPay, TSD and Honest Money the full history is readable (the earlier request asked for approval before the flip); owner or helper disables the two older Maps browser keys in Google Cloud if still active; confirm the two earlier backend projects are gone or locked down (one still answers, the other did not respond); switch on GitHub secret scanning with push protection, dependency alerts and branch protection — all need the owner's Google Cloud / GitHub access.
- [ ] Later, low priority: rename the used-signature table, which now also holds card and Give signatures (auditor note, not blocking).
- [ ] Not done: capacitor app id and assetlinks placeholder still carry old names (native boundary; needs a rebuilt binary to change).

## Auditor Gate 1 conditions for the TSD connection (Dec 9)
- [x] Condition 1: one wallet can receive for only one Bridge identity (unique rule + plain refusal).
- [x] Condition 2: "Re-check delivery" action for wallets that already have bank details.
- [x] Condition 3: auditor accepted the outsider refusals plus the live privilege listing in place of a signed-in request; sign-in settings stay unchanged.
- [x] Auditor verified `a728a8e`: wallet side cleared for the no-funds Gate 1 once condition 4 is done.
- [x] A re-check that finds a mismatch is saved and bank details stay withheld after reload until a re-check passes (auditor to verify).
- [ ] Before general release (auditor): Bridge written position (L10), popup-era wallet behaviour, atomic daily cap, tell TSD a re-check uses two of its shared calls — wait on partners/owner.
- [ ] Condition 4: `TSD_PARTNER_SECRET` is saved here (owner, Dec 9) and TSD Bridge reports its half saved as `NECTARGIVE_TSD_PARTNER_SECRET`; both ahead of TSD clearance, owner keeping them. A signed harmless nonce request at 19:18 UTC returned 401 `partner_auth`, identical to a deliberately wrong key, so a match is NOT confirmed: either the values differ or TSD's live site has not picked up its password. Needs: owner to confirm the exact value was pasted (or re-enter), TSD to say whether its live site reads the new password; auditor told of the early save.
- [x] Owner decision (Dec 9, 19:23 UTC): keep `TSD_PARTNER_SECRET` saved despite the auditor's advice to leave it unset until TSD's review is done; owner confirms it is the exact value from TSD's form. Auditor note written.

## Wallet password visibility (Dec 10)
- [x] Check setup, confirmation, unlock, restore, backup and approval password fields; add shared eye controls and inline mismatch feedback without changing institution sign-in.
- [x] Verified mobile (390×844) and desktop (1076×930) setup mismatch/correction, independent eye controls, unfunded wallet creation, reload lock and password unlock with no runtime errors or horizontal overflow; 316 tests across 41 files passed; auditor handoff prepared. Publication remains held for independent review.

## Favorite causes and cause links (Dec 10)
- [x] Giving section on the wallet home, right under Top up: favorite causes, the one being supported, Add a cause, Scan to pay.
- [x] More than one favorite (device-only shortlist, up to 12); star on the Give page adds or removes; Give page back arrow returns to the wallet.
- [x] Cause link `/#churchname` (also on /wallet and /give): offers the cause from NectarPay's verified list; nothing changes without the owner's approved choice.
- [x] Owner chose (Dec 10): one active cause at a time; purchases support it until the person switches.
- [x] Auditor cleared to publish (Dec 10); real-phone link test is listed under the next section.


## Choose a cause at the start (Dec 10)
- [x] Owner chose: every wallet with no saved cause (new and existing) gets a "Who do you want to support?" step each time the wallet opens, with "Not now".
- [x] Camera: scanning a cause's code (this wallet's own link with #name) offers that cause; it still needs the owner's approved choice.
- [x] Auditor cleared `056bd23` + `662c6a4` to publish (Dec 10, 329 tests, no changes requested). Two cosmetic notes left as is: one signed read per visit to the home or Give page; a possible brief flash of the step on a wallet switch without reload.
- [ ] After publishing, on real phones: camera reading a printed cause code (iPhone and Android), the approval prompt on choosing, a cause link opened from an installed home-screen copy, a list longer than six causes.
- [ ] Printed cause codes for institutions are not made yet.

## Top up leads with a USDC address; Bridge Topup hidden (Dec 10)
- [x] Dec 12: corrected USDC requests to sign as the main receiving wallet instead of the separate card-settings identity; registration also requires owner/destination equality. Existing card, Give and bank identities unchanged.
- [ ] Dec 12 correction publication and Bobby's live address-setup retry await independent audit; no real deposit approved or exercised.
- [x] Owner asked: hide Bridge Topup (keep the code) because Bridge has no bank pull; lead Top up with one big copyable "send USDC on Ethereum or Base" address created automatically by TSD Bridge.
- [x] Built: address panel on the Top up screen, wallet-signed registration with TSD (no Bridge customer, nothing stored), Bridge Topup button hidden, PYUSD guides warn that the big address is USDC only.
- [x] Checked on a phone-sized screen with an unfunded test wallet: real nonce from TSD, failed registration shows no address, a stand-in "ready" reply shows the address and copies it. No TSD account was created by the test.
- [ ] Not exercised: a real registration through this new route, and a real deposit arriving as TSD. Independent audit before publishing; Gate 2 (TSD custody, sweep and issuer evidence) still open.
- [x] Owner first chose everyone (Dec 10), then accepted the auditor's condition: approved wallets first until one small deposit arrives. Both USDC nonce and registration calls now require the approved-wallet list before any TSD call, with no existing-customer exception; unapproved wallets see the guides-only message. Owner wallet ending HvBnc added to the live approved list Dec 10; no TSD registration or deposit made by that list addition.
- [x] Gate verified Dec 10: 339 tests across 43 files and typecheck pass; phone-sized browser run with an unapproved unfunded wallet received the real server refusal (`approved: false`), showed no address or Try again, opened the guides, and had no page errors or horizontal overflow. No TSD registration was made. Approved-wallet live registration and a real deposit remain unexercised.
- [ ] PayPal and Venmo send PYUSD, which the new address does not take; those two guides still depend on the older TSD connect window. Owner to decide whether to keep them.

## NectarPay audit re-check (Dec 10, nectarpay-app 2343ec0 + 7d674f9) — not this project
- Reviewed for impact on the wallet: none. This wallet neither receives giving-sale reports nor sends the institutions feed; no wallet code change requested or made.
- [ ] Owner: in Google Cloud, restrict every public Maps browser key (this wallet's included) to our own site addresses and the Maps APIs it uses, with a quota cap — needs the owner's Google Cloud access.
- [ ] For the NectarPay and NectarGive (institution portal) chats, not here: L-1 DNS preflight on the give-sale sender, L-2 rep email in data-sharing terms, L-4 diagnostic fields, confirm the feed cadence against the 24 h alert, publish/requeue webhooks, MFA on the new admin account, archive the old repo.

## First real USDC deposit test (Dec 12)
- Address setup through Top up worked for the approved wallet ending CYzLgb: TSD Bridge returned receiving address ending 311f19 (Ethereum or Base, min $10, max $100,000, no fee).
- Bobby sent 22 USDC. Checked 03:52 UTC: 22.000000 USDC sits at that address on Base (0 on Ethereum); TSD balance of the wallet still 0.
- Open: TSD Bridge to confirm it detected the deposit and delivers 22 TSD; auditor to be told a real deposit was sent ahead of the money-test clearance. Re-check the wallet's TSD balance.

## Permanent USDC address reuse (Dec 12)
- [x] Bobby reports the $22 test delivered; uploaded screenshot shows 22.00 TSD. Independent TSD processing evidence and audit clearance remain separate.
- [x] Save only server-validated receiving details permanently; reuse them before any TSD nonce/provisioning call. Keep signed ownership, pilot gating, immutable binding and no browser-storage trust.
- [x] 350 safety tests pass; real unapproved refusal checked in phone preview; phone and desktop saved-address/copy/reopen/reload checks pass with a controlled saved-record reply. Updated guide and auditor handoff prepared. Live permanent-record registration has not been exercised.
- [x] Dec 12 auditor report 13 clears eaede608 for publication with the pilot list intact; existing wallets need one final verified retrieval to populate the new record, not guessed historical backfill.
- [ ] General access: requires independently reviewed daily idempotent delivery re-check with disable/"Don't send funds" handling, refreshable minimum/maximum/fee without repointing, and TSD's written open-registration acceptance and rate-limit numbers. Do not lift the list before all three conditions are cleared.
- [ ] Auditor evidence: live table/column grants output, Base deposit transaction and TXC credit transaction; first post-release owner opening must retain the address ending 311f19. Report 13 also confirms only bank mode is hidden; step-by-step guides keep the older gated TSD connection.

## Opening USDC address setup to everyone (Dec 12)
- [x] Built `3208e45`: saved addresses are confirmed with TSD at least daily; a mismatch or pause hides the address with "Don't send funds"; limits and fee refresh on every confirmation. Awaiting independent review.
- [x] TSD Bridge's written acceptance received (Dec 12): open registration accepted with conditions — 100 first-time wallets per UTC day enforced by NectarGIVE, 20 shared requests a minute, $10 minimum, $100,000 maximum, 0% fee, USDC on Ethereum or Base.
- [x] TSD's one-minute fresh-wallet test (wallet ending YHgpx): TSD's record shows registration 20:24:45 UTC, 11.11 USDC found 56 s later, 11.11 TSD minted 94 s after registration. Checked here on two public Base endpoints: transaction 0xf7167b5b…4d88 succeeded in block 69,583,690 (20:25:13 UTC), 11.11 USDC to the address ending 69dB1d, which matches this wallet's saved record. The TXC-side mint is TSD's own node reading, not re-read here.
- [x] Built the daily ceiling: a brand-new wallet takes one of 100 places per UTC day (and at most 5 a minute) before TSD is contacted; saved wallets and daily checks take none. Dry run against the live database (undone, nothing saved): 5th new wallet in a minute refused, 101st new wallet of the day refused, a wallet already holding a place still passes. 363 tests pass.
- [x] The approved-wallet list is still in force (`USDC_PILOT_ONLY` true). Opening to everyone is that one switch.
- [x] Auditor report 15 (Dec 12): `3208e45` cleared to publish with the list on; TSD's acceptance meets condition 3; the 22 USDC deposit and 22 TSD mint verified by the auditor on public data.
- [x] Built the auditor's other two items: a limiter in front of TSD (one attempt per wallet per minute, 6 attempts a minute for everyone, one registration per started attempt, "Too many tries" with no TSD call) and the wording "Don't send funds until it's confirmed" after an unreadable reply. Dry run on the live database undone, nothing saved.
- [ ] Auditor: review `29454d2` (daily ceiling) and the limiter commit. Not published until then, because publishing sends the whole current version.
- [ ] After that review: publish; Bobby opens Top up in the wallet ending CYzLgb (address must end 311f19), opens it again a day later so the daily check is seen to pass; then the auditor clears turning the list off (one-line change).
- [ ] TSD Bridge owes the auditor: the evidence archive named in the acceptance (incl. migration 0079 smoke source and read-back) and an explanation of the 15 h 32 min between the 22 USDC deposit and its credit. These close TSD's Gate 1/Gate 2; the auditor did not make them a condition of lifting the list.
- [ ] The hidden Bridge one-tap route uses the same TSD allowance without this limiter; it needs an approved Bridge customer and stays hidden.
- [ ] The 5-a-minute figure is our own choice (half of TSD's 20 shared requests); TSD has not been asked to confirm it.

## USDC address setup opened to everyone (Dec 12, 21:27 UTC)
- [x] Auditor report 16 cleared `542146b` (published 21:12 UTC, list on) and cleared the switch in advance after a live re-check.
- [x] Live check on the published site, read from the records: wallet ending YHgpx re-checked with TSD after its last-checked time was cleared (21:24:00, same address 69dB1d); wallet ending CYzLgb saved 311f19 first-time (21:25:22) using one daily place and one limiter attempt. Re-check was done on YHgpx rather than CYzLgb because CYzLgb had no saved row yet.
- [x] List switched off in `3ee0f71` (constant plus two test files); 366 tests pass; publication requested 21:27 UTC.
- [ ] Auditor: confirm the `3ee0f71` diff (file `nectargive-usdc-list-lifted-audit-dec12.md`).
- [ ] Confirm from a wallet that was never on the list that Top up shows an address on the published site.
- [ ] Third deposit: 12.12 USDC to 69dB1d (Base tx 0xb81329d6…cd96, 21:15:38 UTC, swept 21:16:32). Owner reports it arrived; credit transaction not re-read here.
- [ ] TSD Bridge still owes the auditor its evidence archive and the explanation of the 15 h 32 min credit delay on the 22 USDC.
- Later, if volume grows: count only completed registrations toward the 100 a day; ask TSD to raise its 20-a-minute allowance before raising ours.
- [x] 21:30 UTC: published version is `f0a45a8` (list off). 12.12 USDC credited: wallet ending YHgpx reads 23.23 TSD on our node (21:33 UTC).
- [x] TSD Bridge's evidence archive (identical to the 20:20 upload; 52 of 53 checksums verify, the list's own line cannot) and its 15½-hour explanation received and passed to the auditor with a cover note (`nectargive-auditor-package-cover-dec12.md`). TSD's review is the auditor's.
- [ ] Auditor questions likely for TSD: other members' Base deposits during the 46-hour recording stop, an end-to-end test for no-login accounts, deposits older than the 5½-hour search window, receipt-based confirmation.
- [x] Auditor (21:37 UTC upload): TSD Gate 1 items 1–5 closed, Gate 2 items 7–9 closed at TSD `ff310a7`, item 10 moot while Bridge Topup is hidden, 15½-hour explanation accepted. Nothing on the TSD side blocks open USDC addresses.
- [ ] That report was written before the auditor saw the list-off hand-over: its steps 1–4 are already done (published, both checks, switch). Remaining: auditor confirms the `3ee0f71` diff. CYzLgb's last-checked time was cleared at 21:38 UTC so the owner can repeat the re-check on that exact wallet, as the auditor's step 3 words it.
- [x] Auditor confirmed (21:41 UTC): `3ee0f71` is the cleared switch and nothing else; later commits are notes only; 366 tests pass. USDC address route is live for every wallet with no open condition on the NectarGIVE side. The re-check on YHgpx satisfies the condition.
- [ ] Owner: open Top up on the published site from a wallet that was never on the list and see an address appear (auditor's one remaining ask).
- [ ] Questions for TSD Bridge, not conditions: how many orders the 16:32 UTC backfill created beyond the two named; the receipt-based confirmation package.
- [ ] Still untried: real-phone checks for the Give and password features. Bridge.xyz's written position is moot while Bridge Topup is hidden.

## iPhone home-screen wallet transfer (Dec 13, design only)

- [x] Auditor report 21 reviewed the design: relay (Option A) acceptable in principle with conditions; permanent copy in the icon link (Option B) rejected; key-in-link route discouraged because iOS likely opens the manifest `start_url` and a platform analytics script runs before app code. Auditor recommends a typed one-time pairing code instead. No code exists; nothing cleared.
- [x] Builder note for the redesign: a key derived from a short typed code adds little protection against the server itself, so the honest claim is "server briefly holds a password-locked copy, as cloud backup already does"; code length and attempt limits must make guessing impractical.
- [x] iPhone wording built (`a30e9ed`, two files, text only); preview-checked at phone size with icon state simulated; 381 tests pass; guide v26; handoff `nectargive-iphone-wording-audit-dec13.md`.
- [x] Dec 13: auditor report 22 cleared the iPhone wording (`a30e9ed`) to publish; publish requested from `b25da66` (notes only on top). Not yet confirmed served.
- [ ] Real-iPhone check after publishing (the member who reported it): the three ways to bring the wallet in, and the "Open as Web App" switch; remove that sentence if a device contradicts it.
- [ ] Optional auditor tidy, not built (any text change needs a fresh review): say "your recovery words" instead of "your 12 words", since coins hold 12 or 24.
- [x] Report 22 on typed-code transfer design v2: acceptable shape; build deferred until the wording has been tried on a device. If built: derive lookup and key from the whole 12-character code; global caps 30 creates/min and 60 failed redeems/min, anything but a clear "ok" refuses; one message for miss/expired/used on the icon side; copy-and-paste rejected; disjoint envelope action names; limiter-first redeem with constant failure message and no request logging; origin-bound associated data; refuse when a wallet exists; inner blob validated with the backup schema; no wallet address in the row; returns to the auditor as a commit before publication.
- [x] Typed-code transfer design v2 written (`nectargive-iphone-icon-transfer-design-v2-dec13.md`): 6+6 code, 10-minute single-use relay, password to start, copy/paste alternative raised.
- [ ] Build the typed-code transfer — waits on auditor review of design v2; no code exists.
- [ ] Still open, not blocking: full id or Receive address for the photographed +10 TSD payment; a never-listed wallet trying Top up on the live site.

## Simpler first-install setup and immediate backup (Dec 15)
- [x] Put **Create a new seed phrase** first and **Scan a Cold Storage Coin** second; keep import and both restore routes available.
- [x] Newly generated phrases require the existing backup-strong password rule (12+ characters and three character types); coin and imported-wallet setup keep the 8-character minimum.
- [x] Immediately offer the existing encrypted Honest Money backup after a new phrase is created. **Not now** is available; the cause prompt waits until the backup prompt is closed, and skipping does not mark the wallet as backed up.
- [x] Verified at 390×844 and 1280×1800: order, 12-word confirmation, weak-password refusal, creation, backup-first prompt, skip, cause-second prompt, reload/unlock and backup reminder returning. 383 tests across 48 files pass; preview builds are clean.
- [x] Auditor report 23 cleared `ead17b7` to publish (Dec 15), no required changes: seven files, 383 tests, no custody or storage change.
- [x] Bobby chose to set Stripe aside so the cleared change can go live: the Stripe wallet code, public webhook route, security-header additions and packages are removed from the working code and kept in history at `1a452c7` for review. The two Stripe database tables (already applied to the live database, private, unused) and their migration/type files stay.
- [x] Published Dec 15 from `2f397db` (cleared `ead17b7` plus notes, with Stripe set aside). Live check 15:26 UTC: the wallet script serves "Create a new seed phrase" and "Back up your new wallet"; no Stripe script reference and no Stripe entry in the live security header.
- [x] Once-per-visit **Not now** built (Bobby's choice, auditor note 1): rule in `src/lib/wallet/backup-offer.ts`, cleared on lock and wallet removal; 387 tests across 49 files; phone journey passes (leave and return: no offer; lock and unlock: offer returns; reload: offer returns).
- [x] Auditor report 24 (Dec 15): publish of `2f397db` confirmed served; keeping the six Stripe database-record files accepted; resetting the skip on lock accepted; once-per-visit `fe8875d` cleared to publish (four files, 387 tests).
- [ ] Publish of `fe8875d` HELD: the working code above it also holds the starter TXC gift (`2006ef6`) and no-pin stores (`aa77a6b`), neither reviewed, and publishing sends everything together. Bobby chose (Dec 15) to wait: publish all three together once the auditor clears the starter gift and no-pin stores.
- [ ] Auditor request going forward (report 24): schema changes wait for review before they are applied, because preview and the live site share one database. Note for the auditor: the starter TXC tables (migration `0016`) were applied before this request arrived; they are private and nothing live uses them.
- [ ] Stripe preparation: restore from `1a452c7` after the auditor reviews it (packet `nectargive-stripe-onramp-preparation-audit-dec15.md`); still waiting on Stripe credentials.
- [ ] After publication: one real member completes the Honest Money approval, save, return and restore on a second device before the immediate offer is described as proven.
- [ ] Auditor notes, not conditions: (1) "Not now" is remembered only until the wallet home is re-opened, so never-backed-up generated wallets see the sheet on every return to the wallet tab; a per-visit skip like the cause prompt's would stop that (code change, needs review). (2) Generated wallets with an 8–11 character password are sent to Settings to change it first. (3) A successful backup lands on Settings, not the wallet home.
- [ ] Next guide version: remove Part 5 gap 1 (Settings does have a change-password control) and correct A1's wording on when the backup offer returns.

## Stripe embedded USDC top-up (Dec 15)
- [x] Bobby supplied Stripe dashboard evidence of live-mode Crypto Onramp approval; hosting domains are already registered.
- [x] Use the website Embedded onramp from the guides Bobby supplied, customized to NectarGIVE's dark theme. Lock each purchase to native USDC and the wallet's fresh, server-verified permanent receiving address; retain the manual address and step-by-step guides.
- [x] Prepare the wallet interface, signed session creation, verified status webhook, durable status history and safety tests without contacting Stripe or receiving credentials. 399 tests across 49 files pass; preview builds are clean. Rolled-back database checks confirm correct delivery survives stale/duplicate notices and wrong address/mode becomes needs_review; no test rows remain. Phone/desktop manual Top up passes with Stripe hidden and no early Stripe script; unsigned webhook returns 401.
- [ ] Independent auditor review of the prepared code before any publication; auditor packet and guide v28 prepared.
- [ ] Wait on Bobby for the Stripe key; no API key, publishable key or webhook signing secret has been received. The secure connection card was declined because the key is not available yet. Bobby's second dashboard screenshot confirms: "These credentials aren't available yet. The Stripe team will contact you soon." The available no-code link is not being used because its basic customization cannot lock each buyer to the wallet's verified receiving address.
- [ ] After credentials: configure secure key storage, run a sandbox purchase, verify the real widget and webhook/status handling and the USDC-to-TSD handoff, then obtain any further auditor clearance before publishing. No live purchase is approved or tested yet.
- [ ] Confirm ACH separately: Stripe's website Embedded onramp guide lists cards, while its Embedded Components material lists ACH. Do not claim the bank-debit requirement is solved by this website integration.

## Starter TXC gift (Dec 15)
- [x] Bobby approved 0.1 TXC per new wallet, released after real wallet activity.
- [x] Built (`2006ef694c2766b058be73c77a976f82ae1e2be3`): sent automatically, once per wallet address, when the wallet's own address holds at least 1 TSD and less than 0.02 TXC. Owner-signed single-use request; server reads the balances itself; database enforces one grant per address, 100 first-time grants a day (10 TXC) and 5 a minute; the signed transaction is saved before it is broadcast so a retry can only re-send the same one. Separate company wallet `TekFHcoeT6K5K8S3gXxEVPLRzMRU525ynS` (key derived from the generated secret STARTER_TXC_SEED; nobody has seen it). Low-balance Telegram alert below 2 TXC. Public health read at /api/public/starter-txc-status.
- [x] 396 tests across 50 files; database rules dry-run and undone; throwaway-wallet checks: fresh wallet refused (no activity), replayed/cross-action/other-owner requests refused, no rows written.
- [ ] NOT tested: a real grant. The company wallet is empty, so signing, broadcast and the "sent" path have never run. Needs Bobby to fund the company wallet with a small amount, then one real wallet with TSD and no TXC.
- [ ] Independent auditor review before publication (`nectargive-starter-txc-audit-dec15.md`). The database tables for it are already in the shared live database, unused by the published site.
- [ ] Known limit for the auditor: someone could pass 1 TSD through many fresh wallets to collect grants; the daily ceiling and the company wallet's balance cap the loss at 10 TXC a day.

## Stores without a map pin (Dec 15)
- [x] Bobby asked (from the NectarPay chat) to drop the map-pin requirement for a store to show up. Built (`aa77a6ba1b6c3546e10a9e3275745d15a5aca3e0`): named TSD stores are listed by name and city even with no pin; they are left off the map, show no distance or directions button, stay listed under a distance limit and sort after stores with a known distance; nearby alerts skip them. Display only; payments and Give untouched. 400 tests across 51 files; phone and desktop list check passes with all six stores.
- [x] Limon Urban Kitchen arrived in the wallet's copy of the directory at the routine refresh (15:43 UTC) and already has a pin, so it does not depend on this change. The three stores this change adds today: Kira Gray, Blockchain Mint, Nectar-Pay.
- [ ] Independent auditor review before publication (`nectargive-no-pin-stores-audit-dec15.md`).

## Report 25 and the three-change publish (Dec 15)
- [x] Report 25 cleared the starter TXC gift (`2006ef6`) and the no-pin stores (`aa77a6b`) with no required changes; with the already cleared once-per-visit "Not now" (`fe8875d`) all three were published together from `b00d05c` (notes only above `aa77a6b`) at about 16:58 UTC. Security scan before publish: three info notes on public directory tables, nothing critical.
- [ ] Starter gift is live but inert: company wallet `TekFHcoeT6K5K8S3gXxEVPLRzMRU525ynS` is empty. Auditor's condition before the sending path is trusted: fund it with a small amount (1 TXC = ten grants), let one real wallet with TSD and no TXC receive the first grant, send the transaction id to the auditor. Until then describe it as "built, unfunded, untested with real coins".
- [ ] Optional, not built (any change goes back for review): (1) repair rule for a stuck pending grant — discard and rebuild a saved transaction only when one of its inputs is confirmed spent by a different transaction id; until then a stuck row is a manual fix. (2) a global per-minute slot taken before the balance reads, like the USDC route.
- [ ] Auditor still wants: the publish hash (sent), the Stripe packet when wanted, the +10 TSD payment's full id or Receive address, a never-listed wallet opening Top up live, the iPhone device checks, a member's backup round trip.

### Report 26 (Dec 15) — publish of `b00d05c` confirmed, no required changes
- Auditor confirmed all three changes are served; starter gift live but unfunded (balance 0, 0 grants).
- Builder check 17:20 UTC at phone width on the live /merchants page: Kira Gray, Blockchain Mint, Nectar-Pay and Limon Urban Kitchen all listed.
- Auditor advice: build the stuck-gift repair before the gift is promoted widely, not before the first real grant. Not built; needs Bobby's go-ahead and a review.
- Still open: fund `TekFHcoeT6K5K8S3gXxEVPLRzMRU525ynS` and one real grant; +10 TSD payment id or Receive address; never-listed wallet Top up; Chad's iPhone checks with iOS version; backup round trip; Stripe packet.

## Seeds hand-off with the wallet's TSD address (Dec 16 2026)
- [x] Seeds buttons carry the unlocked wallet's TSD receive address (`seedsBuyUrl`), shown on /get-tsd before the tap. In preview only.
- [ ] Waits on Seeds: accept `to` on its buy screen, show it, pass it as `buyerAddress` (request in Files). Do not publish our side's wording until Seeds honours it.
- [ ] Waits on Seeds' auditor: public seller list (Seeds commit `165aa0a`) published.
- [ ] After both: one small real purchase, confirm "Coins go to" shows the wallet address and TSD arrives; check the unlocked view on a phone.

## Auditor re-check of `db5da6c` (Dec 16 2026)
- [x] Failed card payments return a plain reason (`cardFailReason`); raw error stays in the server log.
- [x] Live database evidence: row-level security on, zero policies on `nfc_wallet_telegram` and `game_plays`; all three `reward_ledger` triggers installed and enabled; no public table without row-level security.
- [ ] Owner: check GitHub Actions run history for "Generate Android Keystore" in the CryptoPOP source repo (file existed Aug 1 – Oct 27 2026). Not visible from here.
- [x] Written schema reference delivered (`cannabiscoins-live-database-schema-reference-dec16.md`): read-only live catalog snapshot at code `da4cbab`, covering 63 tables, 583 columns, 171 constraints, 150 indexes, 84 policies, 27 triggers, 39 functions, 4 enums, extensions and effective role privileges. No application rows or secrets queried. Auditor to compare it with recovered migrations.
- [ ] Waits on NectarPay: timestamp on the rewards notice.

## Auditor review of the schema reference (Dec 16 2026)
- [x] Live counts for the auditor: admins, gatekeepers, organisation members, organisations, sign-in accounts, email wallets, award rows and organisation keys were all 0.
- [x] Applied (migration `0000_lock_org_awards_and_wallet_secrets`): dropped `Org admins manage pop_awards`; dropped all four policies on `organization_wallet_secrets` (server-only now).
- [x] Email sign-up auto-confirm set explicitly off.
- [ ] Waits on the auditor: proposed SQL narrowing organisation policies to signed-in users and replacing the `user_owns_email` policy call (in `cannabiscoins-database-tidy-ups-dec16.md`). Written, not run.

## USDC switch-on status (Dec 16 2026, 02:30 UTC)
- [x] cannabiscoins.com is live at `55906e6` (partner name `cannabiscoins`, site code `cann`, audit fixes).
- [x] Revised draft terms (`_1`) accepted: no receiving fee, 24-hour re-check window approved.
- [ ] Waits on TSD Bridge: switch `cannabiscoins` on. Signed nonce check still answers `partner_auth`, same as an unknown name.
- [ ] Then: re-run the check, one real address request, one declared small deposit.
- [x] Removed `pop-perks-passport.lovable.app` (another project's address) from identity-check return origins and scanned cause-code hosts; tests refuse it. TSD Bridge requires this published before it switches receiving on.
- [ ] Publish this correction (after our auditor), then tell TSD Bridge.

## Seeds went live (Dec 16 2026, 02:35 UTC)
- [x] Seeds' public TSD seller list answers live (one seller) and our reader accepts it; Seeds' buy screen now reads `to` and `app` (Seeds commit `36ff95c`, read only).
- [x] Found: live cannabiscoins.com (`55906e6`) still shows "list can't be shown" while the preview shows the seller. Likely cause: the server read used `redirect: "error"`, which the published runtime refuses. Changed to `"manual"` and added a warning log. Not confirmed until published.
- [ ] After publish: confirm the seller shows on live /get-tsd; then one small real purchase with an unlocked wallet, confirming "Coins go to" shows the wallet's address.

## Published `334ab68` (Dec 16 2026, 02:45 UTC)
- [x] Auditor cleared `4cf218e` and `334ab68`; published. Live homepage carries `data-commit-sha="334ab68…"`.
- [x] Live /get-tsd at phone width shows the Seeds seller (Cory); the redirect-mode fix was the cause.
- [ ] Tell TSD Bridge the pop-perks-passport removal is live so it can switch `cannabiscoins` on; then re-run the signed check and the declared deposit.
- [ ] One small real Seeds purchase from an unlocked wallet (confirm "Coins go to").
- [ ] Optional, with a later change: limit the localhost return origin to development builds.

## Referral links (Dec 16 2026, 03:20 UTC)
- [x] Invite code is remembered from any landing page (own 30-day cookie, no remote script) and sent with the first Honest Money sign-in; wallet addresses refused as codes.
- [x] Refer card shows a link to Honest Money members only (Bobby's choice); wallet-address link removed.
- [ ] Waits on the auditor, then publish.
- [ ] Waits on Honest Money: forward `?to=https://cannabiscoins.com/` (currently lands on the hub); allow site `cann` to look up a member's code (currently 401).
- [ ] Then: one real member link end to end; view the Refer card with an unlocked wallet.

## Bridge check (Dec 16 2026, 03:18 UTC)
- [x] Signed check for `cannabiscoins` now answers `partner_disabled` (503) instead of `partner_auth`; an unknown name still gets `partner_auth`. TSD Bridge recognises the partner and signature, but receiving is still off.
- [ ] Waits on TSD Bridge: enable permanent receiving for `cannabiscoins`.

## Unified page header (Dec 16 2026, 03:22 UTC)
- [x] One shared header (round back button + title) on POP, Spend TSD, Give, Settings, Help, Tap to Pay, card, transaction, order, My Pass, Events, RSVP and Arcade; back buttons that pointed at the public home now go to the wallet.
- [ ] Not viewed with an unlocked wallet: Tap to Pay, card, transaction and order pages. Left alone: set-up screens, the in-game Arcade header, the event scanner, Manifesto/Terms/Privacy.

## Balance stuck at 0 and auditor hold on pending TSD (Dec 16 2026, 04:10 UTC)
- [x] Cause of the 0.00 balance: the TSD token setting held a placeholder, so the balance read was skipped. Bobby re-entered it as 39; the preview now shows 19.64 for his address, which the network confirms holds 19.64 TSD.
- [x] Auditor did not clear `f1405c7`. Built with Bobby's go-ahead: pending TSD counts only when the sender's TSD covers it, confirmed amounts show only when the token network reports the transfer valid, wording softened, tests added (423 pass). Awaiting re-review.
- [x] Auditor cleared `990337c`; published 04:18 UTC, live stamp reads `990337c` at 04:23 UTC with the new wording and verified history rows. The earlier 0.00 on the live site was the 04:08 publish still rolling out.
- [ ] Bobby: who pressed Publish at 04:08 UTC (`f1405c7`, before clearance)? Not the developer agent.
- [ ] Bobby: one small real TSD send from the live wallet; decide whether the starter TXC gift stays on before funding its wallet.
- [ ] Audit follow-ups (non-blocking): show the token network's own amount, sender and recipient for confirmed rows; watch node load from the extra lookups.
- [ ] Not yet seen: a real waiting P2P payment end to end.
- [ ] Keep the published site off the pending-TSD change until that fix is reviewed. `6609082` (header) and `8a17dc7` (referral) are cleared.

## iPhone icon asks to set up again (Dec 16 2026, 17:45 UTC)
- [x] Bobby: reopening the icon shows Create or restore. No code path erases the wallet; HME Wallet (f924db9e) has no fix for it; three reopenings in a test browser keep the wallet. Cause not confirmed.
- [x] Safeguard in preview: second on-device copy of the encrypted wallet (IndexedDB), restored only into an empty slot, never after removal; 6 tests plus a browser check.
- [x] Dec 16, 17:55 UTC: Bobby confirmed setup was completed inside the icon, then closing and reopening offered Create or restore. This rules out a wallet made only in Safari as the explanation; it does not establish why the saved wallet becomes unavailable.
- [ ] Waits on the auditor (storage change), then publish, then a real iPhone check. Live site is still `990337c`, without any of the iPhone changes.
- [ ] Not built: one-tap Safari-to-icon wallet move (needs an audited design).

## Give cause popup switched off (Dec 18 2026, 13:11 UTC)
- [x] Bobby: "can you please turn off the give popup? we're not using that feature just yet." Confirmed the Giving section stays visible.
- [x] `GIVE_CAUSE_PROMPT_ENABLED = false` in src/lib/give/favorites.ts gates `shouldAskForCause`; `causePromptRules` keeps the underlying conditions tested. Giving section, cause links, scan-to-pay and /give unchanged.
- [x] 437 tests across 58 files pass. Browser at 393×852: disposable wallet created through Import a phrase, wallet home reached — popup absent with the flag off, present with it flipped on, absent again after switching back; no page errors.
- [ ] Preview only; not published. Live site is still `990337c`.

## Auditor verdict on the iPhone storage change (Dec 18 2026, 13:27 UTC)
- [x] Auditor cleared `c1a7f38` (also reviewed `f8fca9c`, `3797424`, `ad8948b`). Not a confirmed fix for Bobby's iPhone; needs the real phone after publishing.
- [ ] Not published yet: the preview also holds `b11df4a` (Give popup off) and `301959e` (email package 0.20.0), which the auditor has not seen. Waits on Bobby: publish with them, or send them for review first.
- [ ] Auditor leftovers, not blocking, waiting on Bobby's yes: make Remove wallet wait for and confirm deletion of the second copy; retry the second copy after a password change so an old-password copy cannot come back. Passkey unlock not copied is by design.
- [ ] Auditor never received the first iPhone note (`cannabiscoins-iphone-install-audit-dec16.md`); resend it.
- [x] Dec 18, 13:28 UTC: Bobby chose "Publish everything now" (includes `b11df4a` and `301959e`, unreviewed) and "Fix both" for the auditor leftovers.
- [x] Fix both leftovers in the preview after the publish (removal waits for and confirms the second copy is gone; password change retries the second copy); needs one more auditor look before going live.
- [x] Published at 13:29 UTC from `d115878` (cleared `c1a7f38` plus `b11df4a`, `301959e`). Live stamp read `d115878` at 13:31 UTC.
- [x] Leftovers fixed in preview only: removal reports confirmed/unconfirmed and tells the person; an unconfirmable second-copy update drops the stale copy. 440 tests pass; browser check covered confirmed removal, refused delete, and clean-up on reopening.
- [ ] Leftover fixes wait on the auditor (`cannabiscoins-wallet-removal-audit-dec18.md`), then publish.
- [ ] Bobby: reopen the iPhone icon on the live version and report whether the wallet holds.

## Wallet-removal fixes published (Dec 18 2026, 14:09 UTC)
- Auditor cleared live `d115878` and leftover fixes `cd839b5` (verdict received 14:08 UTC); Bobby chose "Publish now".
- Published 14:09 UTC; live stamp read `141405f` at 14:09:50 UTC.
- Still open, waiting on Bobby: real iPhone reopening test, one small real TSD send, real card tap before tap-to-pay launch.

## Buy TSD from a person leads the onramp (Dec 18 2026, 15:51 UTC)
- Bobby: "can you put the buy tsd from a person option first? it's going to be our top path for onramping", then chose "First and highlighted".
- Top up sheet: "Buy TSD from a person" is now the first option and the main filled button; the USDC address panel and the step-by-step guides sit below it.
- /get-tsd: the "Buy TSD from a person" section now comes before "Convert USDC to TSD".
- Home page hero: the "Buy from a person" card now comes before "Convert USDC".
- Preview only; nothing published.
- Code commit: `11e82667e940d0697f31f586c5ae2ffdf53f6b73`. Auditor note: `cannabiscoins-onramp-order-audit-dec18.md`. Feature guide v39.

## About history: silver roots and no CANN affiliation (Dec 18 2026, 16:12 UTC)
- Bobby clarified that CannabisCoins began with physical silver cannabis coins, not crypto, and that neither he nor CannabisCoins has anything to do with CANN or other independent cannabis-coin crypto projects.
- Rewrote /about around those silver-coin roots, with a respectful nod to CannabisCoin (CANN), PotCoin (POT), HempCoin (THC) and other early efforts, plus an explicit non-affiliation and no-conversion notice. Removed the old CANN lineage, CANNdy, price and preservation claims.
- Updated the home-page history teaser and the About browser/share descriptions so they no longer claim a 2014 CANN origin.
- Verified at 393×852 and 1280×1800: new story and disclaimer visible, home teaser corrected, no horizontal overflow or browser errors. All 440 tests across 58 files pass; build OK.
- Preview only; not published. Live `d8f2dad` still contains the old CANN lineage. Waits on independent auditor review, then publication.

## About page: non-affiliation disclaimer removed (Dec 18 2026, 16:12 UTC)
- Bobby: "get rid of the 'not CANN' part - no one needs to know that."
- Removed from /about: the "CANN is not us. Neither are the others." section, the "Acknowledgment is not affiliation" line, the "It did not come from CANN" sentence, the "CANN and other cannabis cryptocurrencies" entry in The names plainly, and every "not CANN" / "not us" phrase in the page title, description and share tags.
- Kept: the physical silver-coin origin story, the respectful nod naming CannabisCoin (CANN), PotCoin (POT) and HempCoin (THC), the TSD explanation, and the honest.money link. The home-page history teaser already had no CANN wording and was not changed.
- Verified at 393×852 and 1280×1800: no disclaimer wording anywhere on the page, silver story and nod present, no browser errors. All 440 tests across 58 files pass.
- Preview only; nothing published. Live still `d8f2dad`. Waits on independent auditor review, then publication.

## Seeds seller list not showing on Get TSD (Dec 18 2026, 18:55 UTC)
- Bobby: wants sellers listed on Get TSD; the page showed "can't be shown here right now".
- Cause measured: Seeds answers in 3 to 11 seconds; our read gave up at 6. Raised to 20 s and added a Try again button. Nectar Give Wallet (read only) had done the same with 12 s.
- Verified: three fresh phone-size visits each listed the seller; 440 tests pass. Preview only; waits on auditor, then publication.
- [ ] Optional follow-up: port Nectar Give Wallet's stricter checks (UUID offer ids, USD only). Ask Seeds to answer faster.

## Seeds buyer identity: Honest Money members plus wallet-only buyers (Dec 18 2026, 23:02 UTC)
- [x] Bobby chose “Members use Honest Money”: a buyer with a verified HME session is identified by permanent member UUID; everyone else proves the full wallet receiving address. No separate Seeds login and no forced HME signup for wallet-only buyers.
- [x] Updated the proposed Seeds contract, the wallet-proof comments/tests and the technical rule to describe both paths. No screen, network, payment, database or secret behavior changed.
- [ ] Member path not built: waits on HME approval of the `cann` → `seeds` pair, P2P purpose, issue/verify permissions and exact callback, plus Seeds' receiver and both audits.
- [x] Wallet-only sender remains switched off and unwired; all 449 tests across 59 files pass and the platform build is OK after this documentation-scoped revision. Nothing published.
