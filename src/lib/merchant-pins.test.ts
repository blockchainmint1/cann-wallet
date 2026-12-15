import { describe, expect, it } from "vitest";
import { byDistance, hasPin, pinFrom, withinRadius } from "./merchant-pins";

describe("stores without a map pin", () => {
  it("treats a missing, half-known or impossible position as no pin", () => {
    expect(pinFrom(32.7, -96.8)).toEqual({ lat: 32.7, lng: -96.8 });
    expect(pinFrom("32.7", "-96.8")).toEqual({ lat: 32.7, lng: -96.8 });
    expect(pinFrom(null, null)).toBeNull();
    expect(pinFrom(32.7, null)).toBeNull();
    expect(pinFrom(null, -96.8)).toBeNull();
    expect(pinFrom("", "")).toBeNull();
    expect(pinFrom(Number.NaN, 1)).toBeNull();
    expect(pinFrom(91, 0)).toBeNull();
    expect(pinFrom(0, 181)).toBeNull();
  });

  it("keeps a store with no pin in the list when a distance limit is on", () => {
    expect(withinRadius({ km: null }, 25)).toBe(true);
    expect(withinRadius({ km: 10 }, 25)).toBe(true);
    expect(withinRadius({ km: 100 }, 25)).toBe(false);
    expect(withinRadius({ km: 100, online: true }, 25)).toBe(true);
    expect(withinRadius({ km: 100 }, 0)).toBe(true);
  });

  it("sorts stores with no known distance after the nearest ones", () => {
    const list = [{ id: "nopin", km: null }, { id: "far", km: 50 }, { id: "near", km: 2 }];
    expect(list.sort(byDistance).map((m) => m.id)).toEqual(["near", "far", "nopin"]);
  });

  it("only stores with a pin go on the map", () => {
    const list = [{ id: "a", lat: 1, lng: 2 }, { id: "b", lat: null, lng: null }];
    expect(list.filter(hasPin).map((m) => m.id)).toEqual(["a"]);
  });
});
