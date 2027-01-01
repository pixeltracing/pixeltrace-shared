import type { FragmentEvent } from "./events.js";
import { mediaFragment, toTimescale } from "./mp4.js";

export const kFragmentUs = 2_000_000;

export interface EncodedChunk {
  ptsUs: number;
  data: Uint8Array;
  keyframe: boolean;
}

export interface Fragment {
  sequence: number;
  keyframe: boolean;
  /** Where it starts in media time, in ms. */
  startMs: number;
  durationMs: number;
  data: Uint8Array;
  chunks: { offsetMs: number; bytes: number; keyframe: boolean }[];
  /** Left empty here; whoever holds the events fills it. */
  events: FragmentEvent[];
}

function ms(us: number): number {
  return Math.round(us / 1000);
}

/**
 * Groups encoded chunks into fragments on one gapless timeline.
 *
 * A chunk's duration is only known once the next one arrives, so the newest
 * chunk is always held back. Whoever feeds this must therefore follow the last
 * chunk of a burst with another one (see the worker's tick frames), or call
 * `close`.
 */
export class Fragmenter {
  private pending: EncodedChunk[] = [];
  private sequence = 0;

  /** Where the emitted timeline ends, in us. */
  endUs = 0;

  /** How long a fragment of steady motion runs before it is cut, in us. */
  spanUs = kFragmentUs;

  /**
   * Adds a chunk. Returns the fragment it completes, if any: a keyframe always
   * opens a new fragment, `cut` forces one, and otherwise a fragment closes
   * once it spans `spanUs`.
   */
  push(chunk: EncodedChunk, cut = false): Fragment | undefined {
    const first = this.pending[0];
    const due =
      first !== undefined &&
      (cut || chunk.keyframe || chunk.ptsUs - first.ptsUs >= this.spanUs);
    const out = due ? this.emit(chunk.ptsUs) : undefined;
    this.pending.push(chunk);
    return out;
  }

  /** Emits everything held, with the last chunk lasting until `endUs`. */
  close(endUs: number): Fragment | undefined {
    return this.pending.length > 0 ? this.emit(endUs) : undefined;
  }

  private emit(endUs: number): Fragment {
    const chunks = this.pending;
    this.pending = [];
    const startUs = chunks[0]!.ptsUs;
    // Durations are differences of rounded times, so rounding never
    // accumulates across samples or fragments.
    const ends = chunks.map((_, i) => chunks[i + 1]?.ptsUs ?? endUs);
    this.endUs = endUs;
    this.sequence += 1;
    return {
      sequence: this.sequence,
      keyframe: chunks[0]!.keyframe,
      startMs: ms(startUs),
      durationMs: ms(endUs) - ms(startUs),
      data: mediaFragment(
        this.sequence,
        toTimescale(startUs),
        chunks.map((c, i) => ({
          data: c.data,
          duration: toTimescale(ends[i]!) - toTimescale(c.ptsUs),
          keyframe: c.keyframe,
        })),
      ),
      chunks: chunks.map((c) => ({
        offsetMs: ms(c.ptsUs - startUs),
        bytes: c.data.length,
        keyframe: c.keyframe,
      })),
      events: [],
    };
  }
}
