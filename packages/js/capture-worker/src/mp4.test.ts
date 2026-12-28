import { describe, expect, it } from "vitest";
import { initSegment, mediaFragment } from "./mp4.js";

interface Box {
  type: string;
  body: Uint8Array;
}

function boxes(bytes: Uint8Array): Box[] {
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  const out: Box[] = [];
  for (let at = 0; at < bytes.length; ) {
    const size = view.getUint32(at);
    expect(size).toBeGreaterThanOrEqual(8);
    expect(at + size).toBeLessThanOrEqual(bytes.length);
    out.push({
      type: String.fromCharCode(...bytes.subarray(at + 4, at + 8)),
      body: bytes.subarray(at + 8, at + size),
    });
    at += size;
  }
  return out;
}

function find(bytes: Uint8Array, ...path: string[]): Uint8Array {
  let body = bytes;
  for (const type of path) {
    const next = boxes(body).find((b) => b.type === type);
    if (!next) throw new Error(`no ${type} box`);
    body = next.body;
  }
  return body;
}

function u32(bytes: Uint8Array, at: number): number {
  return new DataView(bytes.buffer, bytes.byteOffset).getUint32(at);
}

const kAvcC = new Uint8Array([1, 0x42, 0, 0x1f, 0xff, 0xe1, 0, 0]);

describe("initSegment", () => {
  it("is ftyp + moov carrying the encoder's avcC verbatim", () => {
    const init = initSegment(1280, 720, kAvcC);
    expect(boxes(init).map((b) => b.type)).toEqual(["ftyp", "moov"]);

    const stsd = find(init, "moov", "trak", "mdia", "minf", "stbl", "stsd");
    const avc1 = boxes(stsd.subarray(8))[0]!;
    expect(avc1.type).toBe("avc1");
    expect(new DataView(avc1.body.buffer, avc1.body.byteOffset).getUint16(24)).toBe(1280);
    expect(new DataView(avc1.body.buffer, avc1.body.byteOffset).getUint16(26)).toBe(720);
    expect(boxes(avc1.body.subarray(78))).toEqual([{ type: "avcC", body: kAvcC }]);
  });

  it("is byte-identical for identical input", () => {
    expect(initSegment(1280, 720, kAvcC)).toEqual(initSegment(1280, 720, kAvcC));
  });
});

describe("mediaFragment", () => {
  const samples = [
    { data: new Uint8Array([1, 2, 3]), duration: 3000, keyframe: true },
    { data: new Uint8Array([4, 5]), duration: 6000, keyframe: false },
  ];
  const fragment = mediaFragment(7, 2 ** 33 + 5, samples);

  it("is moof + mdat with the samples back to back", () => {
    expect(boxes(fragment).map((b) => b.type)).toEqual(["moof", "mdat"]);
    expect([...find(fragment, "mdat")]).toEqual([1, 2, 3, 4, 5]);
    expect(u32(find(fragment, "moof", "mfhd"), 4)).toBe(7);
  });

  it("writes a 64-bit decode time", () => {
    const tfdt = find(fragment, "moof", "traf", "tfdt");
    expect(tfdt[0]).toBe(1);
    expect(u32(tfdt, 4) * 2 ** 32 + u32(tfdt, 8)).toBe(2 ** 33 + 5);
  });

  it("points its data offset at the first sample, from the start of moof", () => {
    const trun = find(fragment, "moof", "traf", "trun");
    expect(u32(trun, 4)).toBe(2);
    const dataOffset = u32(trun, 8);
    expect([...fragment.subarray(dataOffset, dataOffset + 5)]).toEqual([1, 2, 3, 4, 5]);
    // duration, size, flags per sample
    expect([u32(trun, 12), u32(trun, 16), u32(trun, 20)]).toEqual([3000, 3, 0x02000000]);
    expect([u32(trun, 24), u32(trun, 28), u32(trun, 32)]).toEqual([6000, 2, 0x01010000]);
  });
});
