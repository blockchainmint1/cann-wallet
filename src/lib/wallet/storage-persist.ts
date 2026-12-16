/**
 * Ask the browser to keep this site's saved data (the encrypted wallet) instead
 * of treating it as clearable. Best effort: it never throws, never blocks and
 * changes nothing about what is stored. Safari can otherwise delete a website's
 * saved data after a stretch without visits.
 */
type StorageLike = { persist?: () => Promise<boolean>; persisted?: () => Promise<boolean> };

export async function requestDurableStorage(
  storage: StorageLike | undefined = typeof navigator === "undefined" ? undefined : navigator.storage,
): Promise<boolean> {
  try {
    if (!storage?.persist) return false;
    if (storage.persisted && (await storage.persisted())) return true;
    return await storage.persist();
  } catch {
    return false;
  }
}
