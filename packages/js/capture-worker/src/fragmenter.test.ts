import { describe, expect, it } from "vitest";
import { Fragmenter, kFragmentUs, type Fragment } from "./fragmenter.js";

function chunk(ptsUs: number, keyframe = false, bytes = 10) {
  return { ptsUs, keyframe, data: new Uint8Array(bytes) };
}

function feed(f: Fragmenter, chunks: ReturnType<typeof chunk>[]): Fragment[] {
  return chunks.flatMap((c) => f.push(c) ?? []);
}

describe("Fragmenter", () => {
  it("holds the newest chunk until the next one fixes its duration", () => {
    const f = new Fragmenter();
    expect(f.push(chunk(0, true))).toBeUndefined();
    expect(f.push(chunk(33_000))).toBeUndefined();
    const out = f.close(100_000)!;
    expect(out.durationMs).toBe(100);
    expect(out.chunks.map((c) => c.offsetMs)).toEqual([0, 33]);
  });

  it("closes a fragment once it spans the target", () => {
    const f = new Fragmenter();
    const out = feed(f, [
      chunk(0, true),
      chunk(1_000_000),
      chunk(kFragmentUs),
      chunk(kFragmentUs + 500_000),
    ]);
    expect(out).toHaveLength(1);
    expect(out[0]).toMatchObject({ sequence: 1, keyframe: true, durationMs: 2000 });
    expect(out[0]!.chunks).toHaveLength(2);
  });

  it("cuts at a shorter span when given one", () => {
    const f = new Fragmenter();
    f.spanUs = 500_000;
    const out = feed(f, [
      chunk(0, true),
      chunk(250_000),
      chunk(500_000),
      chunk(750_000),
      chunk(1_000_000),
    ]);
    expect(out.map((o) => o.durationMs)).toEqual([500, 500]);
  });

  it("opens a new fragment at every keyframe", () => {
    const f = new Fragmenter();
    const out = feed(f, [chunk(0, true), chunk(100_000), chunk(200_000, true)]);
    expect(out).toHaveLength(1);
    expect(out[0]!.durationMs).toBe(200);
    expect(f.close(300_000)).toMatchObject({ sequence: 2, keyframe: true });
  });

  it("cuts on request, so a tick flushes the burst before it", () => {
    const f = new Fragmenter();
    f.push(chunk(0, true));
    f.push(chunk(50_000));
    const out = f.push(chunk(300_000), true)!;
    expect(out.durationMs).toBe(300);
    expect(out.chunks).toHaveLength(2);
  });

  it("emits durations that sum to the timeline, without rounding drift", () => {
    const f = new Fragmenter();
    const out: Fragment[] = [];
    // 30 fps for a minute: 33333.33us steps do not land on whole milliseconds.
    for (let i = 0; i < 1800; i++) {
      const o = f.push(chunk(Math.round((i * 1_000_000) / 30), i === 0));
      if (o) out.push(o);
    }
    out.push(f.close(60_000_000)!);
    expect(out.reduce((ms, o) => ms + o.durationMs, 0)).toBe(60_000);
    expect(f.endUs).toBe(60_000_000);
  });

  it("has nothing to close when nothing is held", () => {
    expect(new Fragmenter().close(1)).toBeUndefined();
  });
});
