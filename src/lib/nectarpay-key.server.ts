/**
 * The shared key CannabisCoins uses to sign every call to (and verify every call
 * from) NectarPay. A remix must have its own partner key and id; never use
 * the source wallet's legacy fallback or NectarPay's default partner.
 */
export function nectarPayPartnerKey(): string | undefined {
  return process.env["NECTARPAY_PARTNER_KEY"] || undefined;
}

export function nectarPayPartnerId(): string | undefined {
  const id = process.env["NECTARPAY_PARTNER_ID"]?.trim();
  return id && /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id) ? id : undefined;
}
