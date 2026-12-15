import { passwordStrongEnough } from "./hm-backup";
import type { VaultOrigin } from "./vault";

/** New phrases need a password that can also protect their encrypted cloud backup. */
export function setupPasswordError(password: string, origin: VaultOrigin): string | null {
  if (origin === "generated" && !passwordStrongEnough(password)) {
    return "Use 12+ characters with at least three: uppercase, lowercase, numbers or symbols.";
  }
  if (password.length < 8) return "Password must be at least 8 characters";
  return null;
}
