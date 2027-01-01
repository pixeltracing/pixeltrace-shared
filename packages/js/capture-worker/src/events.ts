import type { MessageInitShape } from "@bufbuild/protobuf";
import type { PointerEventSchema } from "@pixeltrace/schema/pixeltrace/coord/v1/events_pb.js";

export type PointerKind = "location" | "down" | "up" | "exit";

export interface PointerEvent {
  /** When it happened, on the clock the page stamps frames with, in us. */
  clockUs: number;
  kind: PointerKind;
  x: number;
  y: number;
}

export type FragmentEvent = MessageInitShape<typeof PointerEventSchema>;

/** The server refuses a fragment that carries more. */
export const kMaxFragmentEvents = 512;

const kMaxHeld = 8 * kMaxFragmentEvents;

/** Holds pointer events until the fragment they happened in is cut. */
export class EventQueue {
  private held: PointerEvent[] = [];

  push(event: PointerEvent): void {
    // Nothing is cut while the encoder or the socket is stuck, and the page
    // keeps sending.
    if (this.held.length < kMaxHeld) {
      this.held.push(event);
    }
  }

  clear(): void {
    this.held = [];
  }

  /**
   * Removes and returns the events for a fragment that starts at `startMs` and
   * ends at `endUs` in media time, which is the page clock less `offsetUs`.
   * Everything held from before `endUs` goes in, since no later fragment can
   * cover it.
   */
  take(offsetUs: number, startMs: number, endUs: number): FragmentEvent[] {
    const due: PointerEvent[] = [];
    const later: PointerEvent[] = [];
    for (const e of this.held) {
      (e.clockUs - offsetUs < endUs ? due : later).push(e);
    }
    this.held = later;

    // Over the cap, a lost location costs a viewer less than a lost press.
    let locations =
      kMaxFragmentEvents - due.filter((e) => e.kind !== "location").length;
    return due
      .filter((e) => e.kind !== "location" || locations-- > 0)
      .slice(0, kMaxFragmentEvents)
      .map((e) => ({
        atMs: Math.max(0, Math.round((e.clockUs - offsetUs) / 1000) - startMs),
        kind: kindOf(e),
      }));
  }
}

function kindOf(e: PointerEvent): FragmentEvent["kind"] {
  const at = { x: e.x, y: e.y };
  switch (e.kind) {
    case "location":
      return { case: "location", value: at };
    case "down":
      return { case: "down", value: at };
    case "up":
      return { case: "up", value: at };
    case "exit":
      return { case: "exit", value: {} };
  }
}
