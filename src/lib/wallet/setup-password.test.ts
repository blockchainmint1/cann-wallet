import { expect, it } from "vitest";
import { setupPasswordError } from "./setup-password";

it("requires a backup-strong password for a newly generated phrase", () => {
  expect(setupPasswordError("simplepass", "generated")).toBe(
    "Use 12+ characters with at least three: uppercase, lowercase, numbers or symbols.",
  );
  expect(setupPasswordError("NectarGive2026!", "generated")).toBeNull();
});

it("keeps the existing eight-character minimum for coin and imported wallets", () => {
  expect(setupPasswordError("simplepass", "coin")).toBeNull();
  expect(setupPasswordError("simplepass", "imported")).toBeNull();
  expect(setupPasswordError("short", "coin")).toBe("Password must be at least 8 characters");
});
