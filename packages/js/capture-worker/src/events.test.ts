import { describe, expect, it } from "vitest";
import { EventQueue, kMaxFragmentEvents, type PointerKind } from "./events.js";

function at(clockUs: number, kind: PointerKind = "location") {
  return { clockUs, kind, x: 0.25, y: 0.5 };
}

describe("EventQueue", () => {
  it("gives a fragment the events before its end, relative to its start", () => {
    const q = new EventQueue();
    // The page clock runs 1s ahead of media time.
    q.push(at(3_100_000));
    q.push(at(3_900_000, "down"));
    q.push(at(4_000_000));
    const out = q.take(1_000_000, 2000, 3_000_000);
    expect(out).toEqual([
      { atMs: 100, kind: { case: "location", value: { x: 0.25, y: 0.5 } } },
      { atMs: 900, kind: { case: "down", value: { x: 0.25, y: 0.5 } } },
    ]);
    expect(q.take(1_000_000, 3000, 4_000_000)).toEqual([
      { atMs: 0, kind: { case: "location", value: { x: 0.25, y: 0.5 } } },
    ]);
  });

  it("puts an event from before the fragment at its start", () => {
    const q = new EventQueue();
    q.push(at(1_500_000, "exit"));
    expect(q.take(0, 2000, 4_000_000)).toEqual([
      { atMs: 0, kind: { case: "exit", value: {} } },
    ]);
  });

  it("drops locations before presses when a fragment is over the cap", () => {
    const q = new EventQueue();
    for (let i = 0; i < kMaxFragmentEvents; i++) {
      q.push(at(i));
    }
    q.push(at(kMaxFragmentEvents, "down"));
    q.push(at(kMaxFragmentEvents + 1, "up"));
    const out = q.take(0, 0, 1_000_000);
    expect(out).toHaveLength(kMaxFragmentEvents);
    expect(out.slice(-2).map((e) => e.kind!.case)).toEqual(["down", "up"]);
  });

  it("forgets what it held when cleared", () => {
    const q = new EventQueue();
    q.push(at(1));
    q.clear();
    expect(q.take(0, 0, 1_000_000)).toEqual([]);
  });
});
