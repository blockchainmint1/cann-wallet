import { describe, expect, it } from "vitest";
import { supportsTsdSend } from "./send-request";

describe("TSD-only payment requests", () => {
  it("accepts TSD requests", () => expect(supportsTsdSend("tsd")).toBe(true));
  it("accepts a plain address without an asset", () => expect(supportsTsdSend(undefined)).toBe(true));
  it("rejects TXC instead of converting the request to TSD", () => expect(supportsTsdSend("txc")).toBe(false));
  it("rejects POP rewards", () => expect(supportsTsdSend("pop")).toBe(false));
  it("rejects phPOP rewards", () => expect(supportsTsdSend("phpop")).toBe(false));
});
