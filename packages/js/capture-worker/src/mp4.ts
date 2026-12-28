export const kTimescale = 90_000;

export function toTimescale(us: number): number {
  return Math.round((us * kTimescale) / 1_000_000);
}

export interface Sample {
  data: Uint8Array;
  duration: number;
  keyframe: boolean;
}

type Part = Uint8Array | number[];

function concat(parts: readonly Part[]): Uint8Array {
  const out = new Uint8Array(parts.reduce((n, p) => n + p.length, 0));
  let at = 0;
  for (const p of parts) {
    out.set(p, at);
    at += p.length;
  }
  return out;
}

function u16(v: number): number[] {
  return [(v >>> 8) & 0xff, v & 0xff];
}

function u32(v: number): number[] {
  return [(v >>> 24) & 0xff, (v >>> 16) & 0xff, (v >>> 8) & 0xff, v & 0xff];
}

function u64(v: number): number[] {
  return [...u32(Math.floor(v / 2 ** 32)), ...u32(v >>> 0)];
}

function ascii(s: string): number[] {
  return [...s].map((c) => c.charCodeAt(0));
}

function zeros(n: number): number[] {
  return new Array<number>(n).fill(0);
}

function box(type: string, ...parts: Part[]): Uint8Array {
  const body = concat(parts);
  return concat([u32(body.length + 8), ascii(type), body]);
}

function fullBox(
  type: string,
  version: number,
  flags: number,
  ...parts: Part[]
): Uint8Array {
  return box(type, [version, ...u32(flags).slice(1)], ...parts);
}

const kUnityMatrix = [
  ...u32(0x10000), ...u32(0), ...u32(0),
  ...u32(0), ...u32(0x10000), ...u32(0),
  ...u32(0), ...u32(0), ...u32(0x40000000),
];

/**
 * `ftyp` + `moov` for one H.264 video track. `avcC` is the encoder's
 * `decoderConfig.description`.
 *
 * The output depends on nothing but its arguments: the server tells a resumed
 * stream from a rebuilt one by comparing init segments byte for byte.
 */
export function initSegment(
  width: number,
  height: number,
  avcC: Uint8Array,
): Uint8Array {
  const ftyp = box("ftyp", ascii("iso5"), u32(0x200), ascii("iso5iso6mp41"));

  const mvhd = fullBox(
    "mvhd", 0, 0,
    u32(0), u32(0), u32(kTimescale), u32(0),
    u32(0x10000), u16(0x100), zeros(10),
    kUnityMatrix, zeros(24), u32(2),
  );
  const tkhd = fullBox(
    "tkhd", 0, 3,
    u32(0), u32(0), u32(1), u32(0), u32(0),
    zeros(8), u16(0), u16(0), u16(0), u16(0),
    kUnityMatrix, u32(width << 16), u32(height << 16),
  );
  const mdhd = fullBox(
    "mdhd", 0, 0,
    u32(0), u32(0), u32(kTimescale), u32(0), u16(0x55c4), u16(0),
  );
  const hdlr = fullBox(
    "hdlr", 0, 0,
    u32(0), ascii("vide"), zeros(12), ascii("VideoHandler\0"),
  );
  const avc1 = box(
    "avc1",
    zeros(6), u16(1), zeros(16),
    u16(width), u16(height), u32(0x480000), u32(0x480000),
    u32(0), u16(1), zeros(32), u16(0x18), u16(0xffff),
    box("avcC", avcC),
  );
  const stbl = box(
    "stbl",
    fullBox("stsd", 0, 0, u32(1), avc1),
    fullBox("stts", 0, 0, u32(0)),
    fullBox("stsc", 0, 0, u32(0)),
    fullBox("stsz", 0, 0, u32(0), u32(0)),
    fullBox("stco", 0, 0, u32(0)),
  );
  const minf = box(
    "minf",
    fullBox("vmhd", 0, 1, zeros(8)),
    box("dinf", fullBox("dref", 0, 0, u32(1), fullBox("url ", 0, 1))),
    stbl,
  );
  const trak = box("trak", tkhd, box("mdia", mdhd, hdlr, minf));
  const mvex = box(
    "mvex",
    fullBox("trex", 0, 0, u32(1), u32(1), u32(0), u32(0), u32(0)),
  );

  return concat([ftyp, box("moov", mvhd, trak, mvex)]);
}

const kKeySampleFlags = 0x02000000;
const kDeltaSampleFlags = 0x01010000;

/**
 * One `moof` + `mdat` holding `samples`, the first decoding at `baseTime`.
 * Times and durations are in `kTimescale` units.
 */
export function mediaFragment(
  sequence: number,
  baseTime: number,
  samples: readonly Sample[],
): Uint8Array {
  // tfhd: default-base-is-moof. trun: data offset, then per-sample duration,
  // size and flags.
  const build = (dataOffset: number) =>
    box(
      "moof",
      fullBox("mfhd", 0, 0, u32(sequence)),
      box(
        "traf",
        fullBox("tfhd", 0, 0x020000, u32(1)),
        fullBox("tfdt", 1, 0, u64(baseTime)),
        fullBox(
          "trun", 0, 0x000701,
          u32(samples.length), u32(dataOffset),
          ...samples.map((s) => [
            ...u32(s.duration),
            ...u32(s.data.length),
            ...u32(s.keyframe ? kKeySampleFlags : kDeltaSampleFlags),
          ]),
        ),
      ),
    );
  const moof = build(build(0).length + 8);
  return concat([moof, box("mdat", ...samples.map((s) => s.data))]);
}
