<div align="center">

<img src="./src/assets/cryptopop-logo.png" alt="CannabisCoins logo: a green cannabis leaf inside a gold coin ring" width="140" />

# CannabisCoins Wallet

### Cash that works for cannabis.

**A non-custodial wallet for the cannabis industry. Hold Texas Stable Dollars on your own phone, pay NectarPay stores at the register, and skip the card networks.**

[Open the wallet](https://cannabiscoins.com) · [Get TSD](https://cannabiscoins.com/get-tsd) · [For shoppers](https://cannabiscoins.com/shoppers) · [For merchants](https://cannabiscoins.com/for-merchants) · [About](https://cannabiscoins.com/about) · Part of the [honest.money](https://honest.money) ecosystem

![Web app](https://img.shields.io/badge/ships_as-installable_web_app-4ADE80?style=flat-square&labelColor=06110B)
![Non-custodial](https://img.shields.io/badge/keys-stay_on_your_device-E9B949?style=flat-square&labelColor=06110B)
![Safety tests](https://img.shields.io/badge/safety_tests-run_on_every_push-22C55E?style=flat-square&labelColor=06110B)
![Network](https://img.shields.io/badge/network-TEXITcoin_%2B_Omni-B48CF2?style=flat-square&labelColor=06110B)
![License](https://img.shields.io/badge/license-MIT-BEF264?style=flat-square&labelColor=06110B)

</div>

---

## What it is

CannabisCoins Wallet is a phone-first wallet that lives on the web. You add it to your home screen from Chrome on Android or Safari on iPhone. There's no app store and no download.

Cannabis businesses are still shut out of ordinary card payments. This wallet gives shoppers and stores a dollar that moves on its own network: **TSD**, the Texas Stable Dollar. There is no separate cannabis coin.

| | |
|---|---|
| **Get TSD** | The part that matters most. Two routes, both ending in your own wallet (see below). |
| **Pay at the register** | Scan a NectarPay store sticker or register QR. The wallet looks up the store and its wallet address, you confirm the amount, and you pay in TSD. |
| **Earn POP** | Every confirmed purchase at a NectarPay merchant earns **1 POP per $1**, rounded up. POP is a reward and not a currency to trade. |
| **Find stores** | A map and list of NectarPay merchants that take TSD. |

Also inside: tap-to-pay NFC cards, Face ID or fingerprint unlock, an in-app Help center, and optional giving to a cause at stores in NectarPay's Give program.

> **Your keys, your money.** The 12-word recovery phrase is created on your device and encrypted with your password. It never reaches our servers. Reloading the page locks the wallet.

---

## Two ways to get TSD

| Route | How it works | Status |
|---|---|---|
| **Convert USDC** | The wallet asks the [TSD bridge](https://tsd.honest.money) for one permanent address. Native USDC sent there on Ethereum or Base arrives as TSD at the wallet's own address. The address is shown only after a fully validated reply; on any doubt the wallet says "Don't send funds". | Built. Waiting on the bridge to switch the `cannabiscoins` connection on, then a declared test deposit. |
| **Buy from a person** | The Get TSD page lists people selling TSD on the [Seeds](https://seeds.honest.money) person-to-person marketplace, with price, fee, range and payment methods. Each button opens Seeds with the wallet's own TSD address, shown to you first. | Built. Waiting on Seeds to publish its seller list and accept the address. |

Limits, fees and networks for USDC always come from the bridge's reply, never from fixed numbers in this code.

---

## The assets

| Token | What it's for |
|---|---|
| **TSD** (Texas Stable Dollar) | What you hold and spend. A dollar-pegged token on the TEXITcoin Omni layer. |
| **POP** | Proof-of-Participation rewards, earned by buying from merchants. Not spendable. |
| **TXC** (TEXITcoin) | The base coin. It pays the small network fees. |

TEXITcoin uses coin type `696969'` (SLIP-44). Learn more at [texitcoin.org/build](https://texitcoin.org/build).

---

## How a store payment works

```mermaid
sequenceDiagram
    autonumber
    actor Shopper
    participant W as CannabisCoins Wallet (phone)
    participant S as Wallet server
    participant N as NectarPay
    participant C as TEXITcoin network

    Shopper->>W: Scan sticker / register QR
    W->>S: Look up this code
    S->>N: Signed partner lookup
    N-->>S: Store, wallet, Give status (signed)
    S-->>W: Verified store details
    Shopper->>W: Confirm amount + Face ID
    Note over W: Builds the payment on the device.<br/>Checks every output, the fee and change<br/>before signing anything.
    W->>C: Broadcast signed TSD payment
    W->>S: Report paid + claim POP
    S->>N: Confirm the sale
    N-->>S: Sale confirmed
    S->>C: Mint POP reward to shopper
    W-->>Shopper: 🎆 "+N POP earned"
```

Giving is optional. If a store is in NectarPay's Give program and the shopper has picked a cause, the payment splits **90% to the store, 8% to the cause, 2% to the Give program**. It goes out as **one** Omni Send-To-Many transaction, so the three shares arrive together and nobody in between can change them. Cause wallets come fresh from NectarPay's **signed** list before every Give payment. Church addresses are never typed into the code or saved.

---

## Security model

This is a live wallet that handles real money, and every change goes through an independent security audit before it's published.

- **Non-custodial.** Keys are generated and encrypted on the device. Unlocked keys stay in memory only. Retired custodial code is kept read-only until old balances are reconciled.
- **Sign only what you meant.** Before signing, every transaction is checked against addresses the device owns, the outputs you intended, and local fee limits. Only TXC and TSD can be sent.
- **A fresh check for every payment.** Outgoing payments and spend-enabling card or Give changes need Face ID, fingerprint or your password, asked for right when you tap.
- **Face ID done right.** A WebAuthn passkey (PRF) wraps a second encrypted copy of the vault. We never store a password, and your biometric data never leaves your phone. If the passkey copy is missing or out of date, the wallet falls back to your password.
- **One custody exception, kept narrow.** NFC tap-to-pay cards use separate per-card "pocket" keys on their own derivation branch, encrypted at rest. Main-wallet keys are never exposed. Partner card calls are HMAC-signed.
- **Signed everything.** NectarPay lookups, cause lists, POP claims and ecosystem wallet links are all signature-checked. Unknown sites fail closed.
- **Locked-down browser policy.** A strict Content-Security-Policy, no third-party tracking scripts on the wallet, and the app can only be framed by itself and the Lovable editor.
- **No double-spending rewards.** Reward redemptions and QR use run inside database transactions, and door-scanner limits need admin approval.

Architecture rules and the reasons behind them live in [`AGENTS.md`](./AGENTS.md).

---

## Tech stack

| Layer | Choice |
|---|---|
| Framework | [TanStack Start](https://tanstack.com/start) v1 (React 19, SSR, server functions) on Vite 7 |
| Runtime | Cloudflare Workers (edge) |
| Styling | Tailwind CSS v4 with design tokens in `src/styles.css`, plus shadcn/ui |
| Backend | Lovable Cloud (Postgres with row-level security, auth, storage, scheduled jobs) |
| Crypto | `@noble/curves`, `@noble/hashes`, `@scure/bip32`/`bip39`, `bitcoinjs-lib`, plus Omni layer encoding |
| Install | Progressive Web App: manifest, service worker, offline page, home-screen install guidance |
| Tests | Vitest wallet safety suite, run on every push |

---

## Project layout

```text
src/
├── routes/                 Pages and API endpoints (file-based routing)
│   ├── index.tsx           Home: two ways to get TSD
│   ├── get-tsd.tsx         Convert USDC, or buy from a person on Seeds
│   ├── shoppers.tsx        For shoppers
│   ├── for-merchants.tsx   For store owners
│   ├── about.tsx           The CannabisCoins story
│   ├── wallet.index.tsx    Wallet home
│   ├── my-pop.tsx          POP balance, history, ways to earn
│   ├── give.tsx            Pick a cause to support
│   ├── nfc*.tsx            Tap-to-pay cards
│   ├── merchants.tsx       Store map and list
│   ├── help.tsx            Help center (shoppers, support, store owners)
│   ├── settings.tsx        Security, backup, Face ID, legal
│   └── api/public/         Partner webhooks: card pay, POP retry, Telegram, release feed
├── lib/
│   ├── wallet/             On-device engine: vault, signing, scan parsing,
│   │                       transaction policy, passkeys, payment approval
│   ├── give/               Give split rule and signed cause list
│   ├── seeds-*.ts          Seeds seller list and buy links
│   ├── nectarpay*.ts       Signed NectarPay proxy (stickers, QR lookup, claims)
│   ├── pop-claim.server.ts POP reward claims and minting
│   ├── nfc-card.server.ts  Card pocket keys and tap-to-pay
│   └── bridge/             USDC to TSD address, bank top-ups, receiving-only delivery
├── components/             UI, including wallet sheets and dialogs
└── styles.css              Brand tokens (colors, fonts, effects)
drizzle/migrations/         Database schema history
docs/                       Living feature guide
```

---

## Running it locally

You'll need [Bun](https://bun.sh) (npm works too).

```sh
git clone <this-repository-url>
cd <repository-folder>
bun install
bun run dev          # http://localhost:8080
```

| Command | What it does |
|---|---|
| `bun run dev` | Start the dev server |
| `bun run build` | Production build for Cloudflare Workers |
| `bun run test` | Run the full wallet safety test suite |
| `bun run lint` | Lint the code |

### Configuration

The browser only gets publishable values, which come from `.env`. Private keys are stored as server secrets in Lovable Cloud and are **never** committed. The main ones, by name:

| Area | Secrets |
|---|---|
| TEXITcoin node and POP minting | `TXC_RPC_URL`, `TXC_RPC_USER`, `TXC_RPC_PASS`, `TXC_WIF`, `TXC_TOKEN_ID`, `TXC_TSD_TOKEN_ID` |
| NectarPay | `NECTARPAY_PARTNER_KEY`, `NECTARPAY_PARTNER_ID` (the wallet partner UUID, not the HME site code), `NECTARPAY_REWARDS_SECRET` for separate merchant-dollar redemption |
| NFC cards | `CARD_KEY_ENC` |
| TSD bridge | `TSD_PARTNER_SECRET` |
| Honest Money ecosystem | `HME_ECOSYSTEM`, `ECOSYSTEM_SITES_URL` |
| Maps, alerts, email | `GOOGLE_MAPS_SERVER_KEY`, `TELEGRAM_API_KEY`, `AWS_SES_*` |

The values above belong to each deployment. If you run your own copy, you need your own partner credentials from NectarPay and Honest Money, and your own keys for everything else; nothing in this repository grants access to the live service.

---

## Tests and CI

```sh
bun run test
```

The suite covers what matters most: transaction signing policy, split-payment checks, scan parsing, passkey and Face ID crypto, payment approval, POP claim signing, NFC card auth, rate limits and the TSD bridge protocol. The `Wallet safety tests` workflow runs it on every push and pull request.

---

## Releases

The live wallet is at **https://cannabiscoins.com**. Work lands on `main` as it is written, so `main` can be ahead of the live site. Every release gets a third-party security review before it goes live.

Found a security problem? Please report it privately to the maintainers rather than opening a public issue.

---

## The Honest Money Ecosystem

CannabisCoins is part of the **[Honest Money Ecosystem](https://honest.money)** (HME): the networks, coins, wallets and tools built around one idea, that money should be honest and stay in the hands of the people who earn it.

| Coin | Network | Notes |
|---|---|---|
| **TXC** | TEXITcoin | The base coin this wallet runs on. SLIP-44 coin type `696969'`. Omni layer 2 carries TSD and POP. |
| **ISK** | ISK | A sister network to TEXITcoin, with coin type `969696'`. |
| **ZCU** | ZCU | See [zerochill.com/build](https://zerochill.com/build). |

The family of tools this wallet works with:

- **[honest.money](https://honest.money)**: ecosystem sign-in, the signed list of trusted sites, and the integration guide at [honest.money/api](https://honest.money/api)
- **[NectarPay](https://app.nectar-pay.com)**: checkout for local merchants, and the Give program's signed list of causes
- **[TSD bridge](https://tsd.honest.money)**: turns USDC into Texas Stable Dollars
- **[Seeds](https://seeds.honest.money)**: the person-to-person marketplace where people sell TSD
- **TEXITcoin and Omni layer 2**: build docs at [texitcoin.org/build](https://texitcoin.org/build)

---

## License

[MIT](./LICENSE). Use it, learn from it, build on it.

---

<div align="center">

Part of the [honest.money](https://honest.money) ecosystem ·
[Terms](https://cannabiscoins.com/terms) ·
[Privacy](https://cannabiscoins.com/privacy) ·
[Manifesto](https://cannabiscoins.com/manifesto)

<sub>Built for a legal, honest cannabis trade. Never financial advice. POP is a reward and not an investment. Follow the law where you live.</sub>

</div>
