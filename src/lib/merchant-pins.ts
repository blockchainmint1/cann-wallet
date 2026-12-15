/**
 * Directory map pins. A named store is listed even before it has a pin; only
 * the map, distance and directions need one. Display rules only — a pin never
 * affects payments or Give.
 */
export type Pin = { lat: number; lng: number };

/** Both coordinates or neither: a half-known or out-of-range position is no pin. */
export function pinFrom(lat: unknown, lng: unknown): Pin | null {
  if (lat == null || lng == null || lat === "" || lng === "") return null;
  const a = Number(lat);
  const b = Number(lng);
  if (!Number.isFinite(a) || !Number.isFinite(b) || Math.abs(a) > 90 || Math.abs(b) > 180) return null;
  return { lat: a, lng: b };
}

export function hasPin<T extends { lat: number | null; lng: number | null }>(m: T): m is T & Pin {
  return m.lat != null && m.lng != null;
}

/** A distance limit removes only stores known to be too far; online stores and stores with no pin stay listed. */
export function withinRadius(m: { online?: boolean; km: number | null }, radiusMi: number): boolean {
  if (radiusMi <= 0 || m.online || m.km == null) return true;
  return m.km * 0.621 <= radiusMi;
}

/** Nearest first; stores with no known distance go after the ones that have one. */
export function byDistance(a: { km: number | null }, b: { km: number | null }): number {
  if (a.km == null) return b.km == null ? 0 : 1;
  if (b.km == null) return -1;
  return a.km - b.km;
}
