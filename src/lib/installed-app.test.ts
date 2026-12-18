import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { installedWalletLaunch } from "./installed-app-launch";

/**
 * The home-screen app is installed from Chrome, so the manifest decides what
 * the owner sees: Chrome reads `display_override` first and picks the first
 * mode it supports. Leading with "fullscreen" is what hides Android's on-screen
 * Back / Home / Recents buttons; "standalone" stays in the list as the fallback
 * for browsers that have no immersive mode.
 */
function manifest() {
  const raw = readFileSync(new URL("../../public/manifest.json", import.meta.url), "utf8");
  return JSON.parse(raw) as {
    name: string;
    short_name: string;
    start_url: string;
    scope: string;
    display: string;
    display_override?: string[];
    theme_color: string;
    background_color: string;
  };
}

describe("installed app manifest", () => {
  it("opens the wallet when the Home Screen icon is tapped", () => {
    const m = manifest();
    expect(m.start_url).toBe("/wallet");
    expect(m.scope).toBe("/");
  });

  it("asks for immersive fullscreen first, then falls back to standalone", () => {
    const m = manifest();
    expect(m.display_override?.[0]).toBe("fullscreen");
    expect(m.display_override).toContain("standalone");
    expect(m.display).toBe("standalone");
  });

  it("keeps the dark ink colours used by the install splash and status bar", () => {
    const m = manifest();
    expect(m.theme_color).toBe("#06110B");
    expect(m.background_color).toBe("#06110B");
  });

  it("labels the installed app Cannabis Coins under the Home Screen icon", () => {
    const m = manifest();
    expect(m.short_name).toBe("Cannabis Coins");
    expect(m.name).not.toMatch(/CannaCoins/);
  });
});

describe("iOS Home Screen title", () => {
  it("shows Cannabis Coins under the installed icon", () => {
    const raw = readFileSync(new URL("../routes/__root.tsx", import.meta.url), "utf8");
    expect(raw).toMatch(/apple-mobile-web-app-title",\s*content:\s*"Cannabis Coins"/);
  });
});

describe("existing installed icons with the old homepage start URL", () => {
  it("opens the wallet on the initial standalone homepage launch", () => {
    expect(installedWalletLaunch("https://wallet.example/", "https://wallet.example/", true)).toBe("/wallet");
  });

  it("does not redirect an ordinary browser homepage visit", () => {
    expect(installedWalletLaunch("https://wallet.example/", "https://wallet.example/", false)).toBeNull();
  });

  it("does not redirect an installed app already opening the wallet", () => {
    expect(installedWalletLaunch("https://wallet.example/wallet", "https://wallet.example/wallet", true)).toBeNull();
  });

  it("keeps an in-app link to the public homepage on the homepage", () => {
    expect(installedWalletLaunch("https://wallet.example/", "https://wallet.example/wallet", true)).toBeNull();
  });

  it("does not redirect again after the old icon's launch was handled", () => {
    expect(installedWalletLaunch("https://wallet.example/", "https://wallet.example/", true, true)).toBeNull();
  });

  it("does not follow a cross-origin navigation entry", () => {
    expect(installedWalletLaunch("https://wallet.example/", "https://other.example/", true)).toBeNull();
  });
});
