/** Browser helpers for Sign in with Honest Money + referral tracking. */
export function hmeLoginUrl(origin: string) {
  return `https://honest.money/sso-login?popup=1&return_to=${encodeURIComponent(`${origin}/sso`)}`;
}

/** Opens the honest.money login popup; falls back to a full-page redirect. */
export function openHmeLogin() {
  const url = hmeLoginUrl(window.location.origin);
  const w = window.open(url, "hme-sso", "width=460,height=680");
  if (!w) window.location.href = url;
}

/** An Honest Money affiliate code, or null. Wallet addresses and URLs are never codes. */
export function cleanHmeRef(value: unknown): string | null {
  if (typeof value !== "string" || !/^[A-Za-z0-9_-]{1,40}$/.test(value)) return null;
  // A long mixed-case string is a wallet address, not an HME code: refuse it so old address-style links track nothing.
  if (value.length >= 26 && /[A-Z]/.test(value) && /[a-z]/.test(value) && /\d/.test(value)) return null;
  return value.toLowerCase();
}

/**
 * The visitor's ?ref affiliate code. Kept in our own 30-day hm_ref cookie (last
 * click wins) because the wallet origin loads no remote tracking script.
 */
export function hmeRef(): string | null {
  try {
    const incoming = cleanHmeRef(new URL(window.location.href).searchParams.get("ref"));
    if (incoming) {
      document.cookie = `hm_ref=${encodeURIComponent(incoming)}; Max-Age=2592000; Path=/; Secure; SameSite=Lax`;
      return incoming;
    }
    const m = document.cookie.match(/(?:^|;\s*)hm_ref=([^;]+)/);
    return m?.[1] ? cleanHmeRef(decodeURIComponent(m[1])) : null;
  } catch {
    return null;
  }
}
