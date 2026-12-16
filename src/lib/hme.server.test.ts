import { createHmac } from "node:crypto";
import { afterEach, expect, it, vi } from "vitest";
import { sendHubEvent, verifyHmeTicket } from "./hme.server";
afterEach(() => { vi.unstubAllEnvs(); vi.unstubAllGlobals(); });
function ticket(changes: Record<string, unknown> = {}) {
  vi.stubEnv("HME_ECOSYSTEM", "audit-test-only-site-key");
  const body = Buffer.from(JSON.stringify({ iss: "honest.money", site: "cann", minerId: "test-member", email: "test@example.org", nonce: "test-nonce", exp: Math.floor(Date.now() / 1000) + 90, ...changes })).toString("base64url");
  return `${body}.${createHmac("sha256", "audit-test-only-site-key").update(body).digest("hex")}`;
}
it("accepts a cann ticket from honest.money", async () => expect((await verifyHmeTicket(ticket())).site).toBe("cann"));
it("rejects the source wallet's np-give ticket", async () => expect(verifyHmeTicket(ticket({ site: "np-give" }))).rejects.toThrow("wrong_ticket_destination"));
it("rejects a ticket for another app", async () => expect(verifyHmeTicket(ticket({ site: "other-app" }))).rejects.toThrow());
it("rejects a ticket from another issuer", async () => expect(verifyHmeTicket(ticket({ iss: "attacker" }))).rejects.toThrow());
it("rejects expired tickets", async () => expect(verifyHmeTicket(ticket({ exp: Math.floor(Date.now() / 1000) - 1 }))).rejects.toThrow());
it("reports activity with matching cann header and service", async () => {
  vi.stubEnv("HME_ECOSYSTEM", "audit-test-only-site-key");
  const fetch = vi.fn().mockResolvedValue(Response.json({ ok: true }));
  vi.stubGlobal("fetch", fetch);
  await sendHubEvent({ event: "service_used", member_id: "test-member" });
  const init = fetch.mock.calls[0]?.[1] as RequestInit | undefined;
  expect(new Headers(init?.headers).get("X-HME-Site")).toBe("cann");
  expect(JSON.parse(String(init?.body)).service).toBe("cann");
});