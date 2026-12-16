# CannabisCoins feature guide — remix readiness addendum

December 16, 2026. This addendum supersedes the source wallet's LIVE labels and hostnames for this remix's sign-in, card, payment and reward readiness. Earlier NectarGIVE statuses below are historical, not verified CannabisCoins launch claims.

## December 16 — public address and Honest Money site code

- Bobby confirmed **https://cannabiscoins.com** as the public address; it responds with the previous published release. The new domain edits in preview use that address for the wallet, newly programmed NFC cards, affiliate invitations, installation fallback, Bridge and older checkout returns, shared cause codes, sitemap/robots and website links inside emails. Exact-host and look-alike-site refusals remain in force. Existing email sender-domain settings were not changed because a CannabisCoins sender domain has not been verified.
- Honest Money now uses site code **cann** (lowercase, exactly as Honest Money stores it); tickets for **np-give** are rejected. The read-only signed trusted-site request is accepted and its signature verifies. Real member sign-in, backup and affiliate round trips have not been tested.
- The wallet now names itself to TSD Bridge as **cannabiscoins** (Bobby, Dec 16), with its own credential. A real USDC address request and a small test deposit are still to be run after auditor review.
- Verification: **405 tests across 52 files passed**; the platform build is clean. A 390×844 browser check rendered the homepage without runtime or console errors, and the running sitemap and robots file both use cannabiscoins.com. No physical card was programmed and no real member sign-in was performed.
- These edits are not published. Independent auditor review is required before release.

## December 9 — homepage tile images

- The three Life together tiles now use distinct generated illustrative photographs: a neighborhood bakery for Shop local, church food-pantry volunteers for Shared purpose, and neighbors at a park gathering for Gatherings.
- Images are illustrative, not photos of verified NectarPay merchants, listed causes or scheduled events. Links, wording, wallet access and payment behavior are unchanged. Lightweight WebP images are served through the project asset system; the main homepage image is unchanged.
- Not published; independent review remains required.

## December 9 — Bridge readiness and existing-account connection

- Updated entry: **Top up → Bridge Topup** now opens Bridge's terms/identity setup directly, without requiring Honest Money/TSD sign-in first. The separate stablecoin option retains its existing guides.
- Direct bank screen verified with an unlocked unfunded wallet at phone and desktop sizes: the existing signed server call read a real new-customer status, Bridge terms were visible, no stablecoin guides or TSD popup appeared, and there were zero browser errors. All 286 wallet tests pass, including three bank-instruction visibility regressions. No identity submission or money movement tested; update remains unpublished.
- Once Bridge verifies the customer, the bank flow requests the TSD receiving account. Bridge delivers USDC, not native TSD, so conversion still needs TSD. Saved bank instructions remain hidden until their destination and network match the verified live TSD connection. This is a clearer starting screen, not removal of receiving-account approval.

- Bridge accepted a live read-only customer-list request with HTTP 200. No identity details were displayed, no customer was created and no money was moved. The wallet's Bridge table exists and has zero customer or bank-account records.
- Automatic TSD setup requires `TSD_PARTNER_SECRET`, which is not configured. The Bridge API key is configured; these are separate connections.
- Dec 9 update: the older "Instant setup" card on the stablecoin screen is retired; "Connect existing TSD account" remains there. When one-tap delivery is switched on, Bridge Topup bank details come only from the "Get my bank details" tap, with "Try again" if TSD does not answer.
- The separate stablecoin screen offers **Connect existing TSD account** before its guides. This opens the existing receiving-only TSD popup. Previously the initial screen had no way to start this connection.
- Existing-account testing requires an unlocked wallet, the user's own TSD/Honest Money sign-in and receiving-only approval. Bridge then requires its terms and hosted identity check before bank details can be issued. Do not send a bank transfer until the complete flow and destination have passed live acceptance and independent review.
- All 283 wallet tests passed, including 25 targeted Bridge/TSD tests. An unlocked, unfunded test wallet at iPhone size displayed the enabled connection button and opened the real `tsd.honest.money/connect` popup without browser errors. Live key acceptance and popup navigation are not proof of completed identity verification, bank-account issuance or TSD settlement. The new button is not published.

## December 6 — iPhone installed icon opens the wallet

- The owner confirmed that **every tap** of the installed iPhone icon landed on the public homepage. The install settings explicitly used `/` as their launch page; there was no evidence of a wallet-session restore failure.
- New installations now launch at `/wallet`. A compatibility redirect handles an existing installed icon that still has the old homepage launch address saved by the phone.
- The redirect applies only to the initial launch of an installed app. Ordinary Safari homepage visits and the in-app **NectarGIVE home** link still open the public homepage. The check runs once per loaded app session so it cannot trap someone in a homepage/wallet loop.
- Wallet security is unchanged: this does not save an unlocked session, bypass a password or Face ID, or keep the wallet unlocked after a reload. Someone with a locked wallet sees the normal unlock screen; someone without a wallet sees setup.
- Verification: **283 tests across 37 files passed**, including nine installed-launch checks. In an iPhone-sized standalone browser run, the old homepage icon path opened `/wallet`, direct `/wallet` launch worked, ordinary Safari stayed on the homepage, and the in-app homepage link stayed on the homepage with no browser errors. A physical iPhone and the published icon have not been tested.
- This change is **not published** and requires independent audit approval. After publication, the owner should test the existing Home Screen icon; reinstalling should not be necessary because of the compatibility redirect.

## November 26 — installation and quicker checkout

- Missing-split investigation: the latest settled sale was **$0.33**, with a signed 10% Give discount and $0.30 merchant minimum. The existing minimum for both giving shares to reach one cent is **$0.50**; therefore this payment correctly went fully to the store. The previous **$1.11** sale was a real three-way transaction: **$1.01 store / $0.08 the chosen cause / $0.02 program**. Speed changes did not remove splitting. Payment review now explains an under-minimum payment before confirmation, and the Give selection page explains the basic $0.50 threshold and possible higher merchant minimum. No thresholds, percentages, saved selections, or settled records changed.

- The homepage now has an **Install** action. The homepage, unlocked wallet and Settings use the browser's own install prompt when available, or show platform-specific instructions otherwise. A dismissed/used prompt is never reused. iPhone/iPad instructions use Safari's Share → Add to Home Screen; Android instructions use Chrome's menu. Embedded previews offer the canonical published website. No new offline caching or service worker was added.
- The home-screen title is **NectarGIVE**, not POP Wallet. Installation still belongs to the browser: a headless browser test cannot prove a physical phone completed installation.
- Both the main wallet scanner and the scanner inside **Send** route merchant payment codes, NectarPay invoice links and printed stickers to the same verified merchant checkout. Plain peer addresses remain in Send.
- Signed Give list and saved-choice reads start together while the scanned sale is loading, rather than waiting until Review and running one after another. **Confirm and pay** always re-reads current Give data and retains local transaction, recipient, fee and biometric/password approval checks.
- The owner clarified the slow step is **Review → Confirm and pay**, approximately six seconds on his phone. Unsigned payment builders now check only the coins selected for that payment, replacing any spent candidate; they no longer check approximately 100 unused coins when one covers the fee. All selected inputs remain checked, and relay still rechecks every signed input. A real read-only three-way draft measured **1,334 ms before / 874 ms after** in separate sandbox runs (network variation applies). That is draft preparation only, not the full phone-screen wait.
- Optional scan-time register notices no longer hold invoice/sticker responses for up to 1.5 seconds. Submitted-payment notices and settlement checks are unchanged. Signed register QR lookup already sends its own paying notice and still gets no duplicate notice.
- The owner's settled $1.80 purchase was a valid Omni type-7 Send-To-Many transaction: $1.63 store, $0.14 chosen cause, $0.03 program. Amounts were verified from the payload and output addresses. Existing paid records were not modified.
- Verification: Android/iPhone/desktop installation dialogs, Escape dismissal, single-use prompt fallback, unlocked unfunded wallet/Settings installation, and a real signed settled invoice through both scanners. The main scanner displayed the real paid invoice in **1,884 ms** in one preview run; this is not an unpaid-checkout benchmark. No payment was made by the assistant. The owner declined sharing an unpaid QR; full Review → Confirm timing on his phone still needs owner testing.
- These changes are **not published** and require independent audit approval. Do not advertise a measured end-to-end speed improvement or completed physical-phone installation yet.

## What testers and support can say

- NectarGIVE has no admin pages. The former directory, push notification and reward management URLs now show Page not found; shopper pages and existing protected services are unchanged.

- The homepage is now community-first: local store discovery, causes and gatherings are available before wallet setup or unlock. It uses NectarGIVE branding, not CCV's organization details.
- The homepage retains the basic wallet's fixed bottom navigation: Wallet, Directory, Events and POP. Homepage footer links are removed; legal pages remain available through Settings.
- **My wallet** opens `/wallet`, retaining the existing setup, password/biometric unlock and wallet dashboard. Coming back home does not unlock or expose balances. Wallet return links from cards, settings, POP and receipts still open the wallet.
- Homepage imagery and editorial content are not proof of live Give settlement, reward delivery, or a listed organization's participation. Existing remix payment blockers below still apply.

- **CannabisCoins** is an installable website at **https://cannabiscoins.com**, not an APK or app-store download.
- Users' main-wallet phrases stay on their devices. Only the approved per-card pocket key is encrypted on the server. Reloading locks the main wallet.
- Card linking/settings are working in the preview: an unfunded card was linked, its daily approval setting changed and read back, then it was shut down and its encrypted key removed.
- New cards default to PIN every tap, approval over **$100 per tap** or **$500 in 24 hours**. Owners can adjust the existing settings. No limits were changed in this request.
- The Telegram connection is **NectarGIVE Notifications**, bot **@nectar_give_bot**. Its protected receiving address is registered; owners still need to connect their Telegram chat through the wallet. Real reply-button approvals are not yet verified.
- Honest Money calls now use **cann** and the read-only signed-list request succeeds. Member sign-in, backups, affiliate permissions and approved-origin round trips still need a real member test.
- The owner chose to retain **POP**, existing managed property **#37**. POP is participation points, not spendable money. NectarPay computes rewards at **1 POP per $1 of full confirmed sale, rounded up**, with the wallet's existing **1,000 POP/day** cap. Separate merchant-dollar rewards are not the same thing.
- NectarPay's partner UUID, shared partner key and dedicated reward issuer secret are saved. A harmless signed lookup on November 25 returned **401 / Invalid partner signature**: NectarPay still needs to verify this wallet's active partner entry and matching credentials. Saving the UUID alone did not prove authorization.
- Card details now offer **Program card** in Android Chrome with Web NFC, or **Copy card address** on other browsers. Programming explicitly overwrites the tag's stored contents with its canonical CannabisCoins URL, checks the UID against the owner's linked card before writing, and verifies the UID and URL on a second tap. It writes no money or private keys and does not lock the tag. Physical-phone acceptance remains unverified.

## Tests already completed

1. Full wallet safety suite: **238 passed**.
2. Browser wallet phrase import/password setup using a public, unfunded test phrase.
3. NFC UID registration, encrypted card-key storage and card row read-back.
4. Card daily limit saved to **$450** for the unfunded test card, then read through the UI.
5. Mobile **390×844** and desktop **1357×907** layouts inspected; no horizontal overflow or browser runtime errors.
6. Test card marked lost; **0 active cards**, **0 encrypted card keys**, **0 card payments** after cleanup. A retired test row remains so its pocket index is not reused.
7. Honest Money signed registry read under the new site identity.
8. Telegram receiver rejected an unsigned request (**401**) and accepted a signed empty update (**200**).

## Phone-test order

1. Obtain auditor approval before publishing changes.
2. Resolve NectarPay's 401 partner refusal; confirm an active matching partner/key and a verified signed read-only not-found response.
3. Open the canonical wallet site; create/import only your own wallet phrase and check locked/unlocked behavior.
4. Sign in with Honest Money and test backup permissions using a real member session.
5. Connect Telegram alerts and verify `/start` enrollment for your wallet.
6. Link a real NFC card. Android Chrome supports NFC reads/programming; iPhone browser uses UID entry/QR and an external NFC tool for programming. Program only a writable NDEF tag belonging to the selected card and verify its NectarGIVE URL. Never lock the tag or program a bank card.
7. Verify the dedicated POP issuer's authorization and fee funds without transferring any shopper keys to the server.
8. Only after separate funds approval, run a small normal merchant payment and confirm NectarPay settlement plus POP history.
9. **Do not test a funded Give card split yet:** inherited fixed program-wallet validation requires correction and third-party review first.

## December 9 — return to wallet after Bridge identity check

- When Bridge's identity check finishes, its page sends the person back to NectarGIVE; the wallet closes that window and re-reads the real status from Bridge. If the window can't close itself, it shows **Back to my wallet**.
- The return page never decides anything: verification status always comes from Bridge.
- Still to come: delivering TSD without the separate honest.money/TSD connection window (waiting on the TSD service).

## Never promise yet

- That all remixed production payments or POP grants work.
- That connecting Telegram automatically enrolls a member or proves approval-button delivery.
- That a trusted-list read proves HME SSO/backup permissions.
- That old source-wallet cards/settings were imported; the remix initially had no card rows.
- That the saved minting key is authorized or funded just because it is set.
- That a progress notice settles a sale, or that a possibly broadcast transaction is safe to resend.

## December 9 — one-tap TSD delivery for Bridge Topup (prepared, not switched on)

- What it will do: after Bridge's identity check, the person taps **Get my bank details** once. The wallet approves its own address for receiving only, on the device, and bank details appear. No Honest Money window, no sign-in.
- Today: nothing changes on screen. TSD Bridge has not switched on its side, so the existing "Connect TSD receiving account" window is still the way through.
- Safety: bank details are created only from TSD's complete, verified answer for that exact wallet, and are shown only to that wallet. They are never moved to another wallet.
- Support note: if someone sees "Automatic TSD delivery isn't switched on yet", they should use the Connect button shown beneath it.

## December 9 — Bridge Topup safety updates after the independent review

- Pilot: only approved wallets can start a new Bridge sign-up. Anyone else sees "open to approved wallets only" with a wallet code and a Copy button; they send that code to NectarGIVE to be added. Wallets already signed up carry on as before.
- A ceiling on new sign-ups per day is in place for when the pilot opens up.
- "Verified" is not the last step: bank details appear only after Bridge also approves bank transfers for the account. Until then the screen says Bridge is still approving bank transfers.
- If a browser blocks the identity window, the wallet now asks the person to allow pop-ups and tap again instead of leaving the wallet (which used to lock it).
- If the delivery address behind saved bank details ever changes, the bank details are hidden and a "don't send money" warning shows.



## December 10 — wallet password entry

- Wallet password fields now have individual Show/Hide eye buttons: setup and confirmation, unlock, cloud/Honest Money restore, wallet settings and password change, backup, and payment-password approval. Passwords start hidden and are hidden again when the field is cleared. The Google backup setting remains hidden; this change does not expose it.
- Setup and password change show an inline mismatch message as soon as a nonempty confirmation differs; correcting either field clears it. Exact case and spaces still matter. The existing minimums, encryption, approval and lock rules are unchanged.
- Support check: enter different setup passwords, check the message, reveal each separately, correct confirmation, create an unfunded test wallet, reload to lock it, then reveal/hide and unlock using its password. Never record real passwords or recovery phrases in screenshots.
- Institution email-link/Honest Money sign-in is untouched. This is a wallet-entry improvement, not password recovery. Independent audit remains required before publication.


## December 16 — story pages recovered from the earlier cannabiscoins.com site

- New public pages: **/shoppers**, **/for-merchants** and **/about**, linked from the homepage and the footer. The wallet's store list stays at /merchants.
- Wording was carried over from the earlier site with the CAN coin replaced by TSD. Removed because they are not true of this wallet or not confirmed: redeeming to USDC, "no mint fee", whole-dollar payments, and loading with USDT, PYUSD, DAI or BNB Chain (the wallet's address takes USDC on Ethereum or Base only).
- Not yet confirmed with NectarPay, so do not promote beyond the page until they are: "pennies per transfer", no monthly minimums or reserve holds, the one-hour staff training, and that app.nectar-pay.com is the right place for a new merchant to start.
- Content only: no payment, signing, Give or database change.

## December 16 — outside security audit fixes (not published)

- **Signed requests are single-use by content.** Card settings, Give choice, USDC address, bank top-up and starter-gift requests are recorded by who sent them, what they asked, when and the request body, so a re-spelled copy of the same signature is refused.
- **Card PIN:** a try is used up before the PIN is checked, so requests sent at the same moment cannot each get a guess; stored PINs are mixed with a server-held secret. No cards existed when this changed. Support note: "Card is busy — tap again" means two taps arrived together.
- **No phone-app build:** the Android and iOS build recipes, the app download address and the app-link files are removed. The wallet is an installable website only.
- **Tidy-ups:** `bitcoinjs-lib` 7.0.5; online backups must use the wallet's full 600,000-round key stretching; card and send errors show plain messages instead of internal details.
- Verification: **411 tests across 54 files passed**; build clean.
