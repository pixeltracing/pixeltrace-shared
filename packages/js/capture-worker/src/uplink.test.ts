import { create, fromBinary, toBinary } from "@bufbuild/protobuf";
import {
  EndOfUpload_Reason,
  UploadControlFrameSchema,
  UploadFrameSchema,
  type UploadFrame,
} from "@pixeltrace/schema/pixeltrace/coord/v1/upload_pb.js";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import type { Fragment } from "./fragmenter.js";
import { Uplink, type DownReason, type Init } from "./uplink.js";

class FakeSocket {
  readyState = 0;
  bufferedAmount = 0;
  binaryType = "";
  sent: UploadFrame[] = [];
  closed = false;
  onopen: (() => void) | null = null;
  onmessage: ((e: { data: unknown }) => void) | null = null;
  onclose: ((e: { code: number; reason: string }) => void) | null = null;

  send(data: Uint8Array): void {
    this.sent.push(fromBinary(UploadFrameSchema, data));
  }
  close(): void {
    this.closed = true;
  }
  open(): void {
    this.readyState = 1;
    this.onopen?.();
  }
  drop(code = 1006, reason = ""): void {
    this.readyState = 3;
    this.onclose?.({ code, reason });
  }
  control(frame: Parameters<typeof create<typeof UploadControlFrameSchema>>[1]): void {
    const bytes = toBinary(UploadControlFrameSchema, create(UploadControlFrameSchema, frame));
    this.onmessage?.({ data: bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) });
  }
  cases(): (string | undefined)[] {
    return this.sent.map((f) => f.frame.case);
  }
  sequences(): number[] {
    return this.sent.flatMap((f) =>
      f.frame.case === "fragment" ? [Number(f.frame.value.sequence)] : [],
    );
  }
}

const kInit: Init = { data: new Uint8Array([1]), codecs: "avc1.42001f", width: 1280, height: 720 };

function fragment(sequence: number, bytes = 4): Fragment {
  return {
    sequence,
    keyframe: sequence === 1,
    startMs: sequence * 2000,
    durationMs: 2000,
    data: new Uint8Array(bytes),
    chunks: [],
    events: [{ atMs: 5, kind: { case: "exit", value: {} } }],
  };
}

function harness() {
  const sockets: FakeSocket[] = [];
  const events = { keyframes: [] as number[], drops: 0, down: [] as DownReason[] };
  const uplink = new Uplink(
    {
      onKeyframeRequest: (reason) => events.keyframes.push(reason),
      onDrop: () => (events.drops += 1),
      onDown: (reason) => events.down.push(reason),
    },
    () => {
      const s = new FakeSocket();
      sockets.push(s);
      return s as unknown as WebSocket;
    },
  );
  return { uplink, sockets, events, latest: () => sockets.at(-1)! };
}

beforeEach(() => vi.useFakeTimers());
afterEach(() => vi.useRealTimers());

describe("Uplink", () => {
  it("sends the init segment ahead of the first fragment, with the protocol version", () => {
    const { uplink, latest } = harness();
    uplink.connect("wss://x");
    uplink.push(fragment(1), kInit);
    expect(latest().sent).toHaveLength(0);
    latest().open();
    expect(latest().cases()).toEqual(["init", "fragment"]);
    const init = latest().sent[0]!.frame;
    expect(init.case === "init" && init.value.protocolVersion).toBe(1);
    uplink.push(fragment(2), kInit);
    expect(latest().cases()).toEqual(["init", "fragment", "fragment"]);
  });

  it("splits a fragment over the message cap into ordered parts", () => {
    const { uplink, latest } = harness();
    uplink.connect("wss://x");
    latest().open();
    uplink.push(fragment(1, (900 << 10) * 2 + 1), kInit);
    const parts = latest().sent.flatMap((f) => (f.frame.case === "fragment" ? [f.frame.value] : []));
    expect(parts.map((p) => [p.partIndex, p.partCount, p.keyframe, p.durationMs])).toEqual([
      [0, 3, true, 2000],
      [1, 3, false, 0],
      [2, 3, false, 0],
    ]);
    expect(parts.map((p) => [p.events.length, p.startMs])).toEqual([
      [1, 2000n],
      [0, 0n],
      [0, 0n],
    ]);
    expect(parts.reduce((n, p) => n + p.data.length, 0)).toBe((900 << 10) * 2 + 1);
  });

  it("resends only what the server has not acknowledged after a reconnect", () => {
    const { uplink, sockets, events, latest } = harness();
    uplink.connect("wss://x");
    latest().open();
    for (const s of [1, 2, 3]) uplink.push(fragment(s), kInit);
    latest().control({ frame: { case: "ack", value: { sequence: 2n } } });

    latest().drop();
    expect(events.drops).toBe(1);
    vi.advanceTimersByTime(500);
    expect(sockets).toHaveLength(2);
    latest().open();
    expect(latest().cases()).toEqual(["init", "fragment"]);
    expect(latest().sequences()).toEqual([3]);
  });

  it("gives up after its retry budget and keeps the backlog for a later connect", () => {
    const { uplink, sockets, events, latest } = harness();
    uplink.connect("wss://x");
    latest().open();
    uplink.push(fragment(1), kInit);
    for (const delay of [500, 1000, 2000, 4000]) {
      latest().drop();
      expect(events.down).toEqual([]);
      vi.advanceTimersByTime(delay);
    }
    latest().drop();
    expect(events.down).toEqual(["failed"]);
    expect(sockets).toHaveLength(5);
    // Only the loss of the open socket counts as a drop, not each failed retry.
    expect(events.drops).toBe(1);

    uplink.connect("wss://x");
    latest().open();
    expect(latest().sequences()).toEqual([1]);
  });

  it("does not retry once the server finalizes or rejects the session", () => {
    const a = harness();
    a.uplink.connect("wss://x");
    a.latest().open();
    a.latest().drop(1000, "finalized");
    const b = harness();
    b.uplink.connect("wss://x");
    b.latest().open();
    b.latest().drop(1008, "unsupported protocol");
    vi.advanceTimersByTime(60_000);
    expect([a.events.down, a.sockets.length]).toEqual([["finalized"], 1]);
    expect([b.events.down, b.sockets.length]).toEqual([["rejected"], 1]);
  });

  it("ends with an end frame after the queue, then stops for good", () => {
    const { uplink, sockets, latest } = harness();
    uplink.connect("wss://x");
    latest().open();
    uplink.push(fragment(1), kInit);
    expect(uplink.end(EndOfUpload_Reason.COMPLETE)).toBe(true);
    expect(latest().cases()).toEqual(["init", "fragment", "end"]);
    expect(latest().closed).toBe(true);
    latest().drop();
    vi.advanceTimersByTime(60_000);
    expect(sockets).toHaveLength(1);
  });

  it("reports an end it could not deliver", () => {
    const { uplink } = harness();
    uplink.connect("wss://x");
    expect(uplink.end(EndOfUpload_Reason.COMPLETE)).toBe(false);
  });

  it("relays keyframe requests", () => {
    const { uplink, events, latest } = harness();
    uplink.connect("wss://x");
    latest().open();
    latest().control({ frame: { case: "keyframeRequest", value: { reason: 1 } } });
    expect(events.keyframes).toEqual([1]);
  });

  it("is congested while the socket is not draining or the backlog is at its cap", () => {
    const { uplink, latest } = harness();
    uplink.connect("wss://x");
    latest().open();
    expect(uplink.congested).toBe(false);
    latest().bufferedAmount = (1 << 20) + 1;
    expect(uplink.congested).toBe(true);
    latest().bufferedAmount = 0;
    uplink.push(fragment(1, (32 << 20) + 1), kInit);
    expect(uplink.congested).toBe(true);
    latest().control({ frame: { case: "ack", value: { sequence: 1n } } });
    expect(uplink.congested).toBe(false);
  });
});
