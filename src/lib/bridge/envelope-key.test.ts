import { expect, it } from "vitest";
import { envelopeKey } from "./bridge.server";

const req = { owner: "TnrA8dWd4eYZekRVHXZjmwMznEDsVGdpsg", ts: 1_800_000_000, action: "update", body: '{"id":"x","n":"1"}' };

it("counts a signed request as used however its signature is written", () => {
  const key = envelopeKey({ ...req, sig: "AAAA" } as never);
  expect(envelopeKey({ ...req, sig: "AAAA " } as never)).toBe(key);
  expect(envelopeKey({ ...req, sig: "a-different-valid-signature" } as never)).toBe(key);
});

it("treats a different owner, action, time or body as a different request", () => {
  const key = envelopeKey(req);
  expect(envelopeKey({ ...req, owner: "TotherWalletAddress1111111111111111" })).not.toBe(key);
  expect(envelopeKey({ ...req, action: "kill" })).not.toBe(key);
  expect(envelopeKey({ ...req, ts: req.ts + 1 })).not.toBe(key);
  expect(envelopeKey({ ...req, body: '{"id":"x","n":"2"}' })).not.toBe(key);
  expect(envelopeKey({ ...req, action: "upd", body: `ate|${req.body}` })).not.toBe(key);
});
