# Native shell (not shipped)

CannabisCoins Wallet is an installable website at https://cannabiscoins.com. There is no APK, no app-store build and no build workflow in this project.

`capacitor.config.ts` and `scripts/patch-native.mjs` remain only because web code imports Capacitor. They point at `cannabiscoins.com` alone. Before any native build is ever produced, it needs its own review: signing keys scoped to the signing step, pinned build actions, and real app-link files.
