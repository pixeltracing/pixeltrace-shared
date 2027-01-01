import { create, fromBinary, toBinary } from "@bufbuild/protobuf";
import {
  EndOfUpload_Reason,
  KeyframeRequest_Reason,
  UploadControlFrameSchema,
  UploadFrameSchema,
} from "@pixeltrace/schema/pixeltrace/coord/v1/upload_pb.js";
import type { Fragment } from "./fragmenter.js";

export const kProtocolVersion = 1;

/** Below the 1 MiB WebSocket message cap, with room for the envelope. */
const kMaxPartBytes = 900 << 10;

const kMaxBufferedBytes = 1 << 20;
const kMaxBacklogBytes = 32 << 20;
const kRetryDelaysMs = [500, 1000, 2000, 4000];
const kOpen = 1;

export interface Init {
  data: Uint8Array;
  codecs: string;
  width: number;
  height: number;
}

/** Why the uplink stopped trying to hold a socket. */
export type DownReason =
  /** The server ended the session; there is nothing left to upload to. */
  | "finalized"
  /** The server refused this client outright. */
  | "rejected"
  /** The retry budget ran out. The backlog is kept for a later `connect`. */
  | "failed";

export interface UplinkEvents {
  onKeyframeRequest(reason: KeyframeRequest_Reason): void;
  /** An open socket was lost. Retries follow. */
  onDrop(): void;
  onDown(reason: DownReason, detail: string): void;
}

/**
 * Owns the upload socket: sends fragments in order, keeps each until the server
 * acknowledges it as stored, and resends the unacknowledged ones after a
 * reconnect.
 */
export class Uplink {
  private ws?: WebSocket;
  private url?: string;
  private queue: { fragment: Fragment; init: Init }[] = [];
  /** How many queue entries the current socket has been handed. */
  private sent = 0;
  private sentInit?: Init;
  private opened = false;
  private attempts = 0;
  private timer?: ReturnType<typeof setTimeout>;
  private backlogBytes = 0;

  constructor(
    private readonly events: UplinkEvents,
    private readonly socket: (url: string) => WebSocket = (url) =>
      new WebSocket(url),
  ) {}

  /** Opens a socket to `url`, replacing any current one. */
  connect(url: string): void {
    this.url = url;
    this.attempts = 0;
    this.open();
  }

  /**
   * Whether the caller should stop producing media: either the socket is not
   * draining as fast as fragments arrive, or the unacknowledged backlog has
   * reached its memory cap.
   */
  get congested(): boolean {
    return (
      this.backlogBytes > kMaxBacklogBytes ||
      (this.ws?.readyState === kOpen &&
        this.ws.bufferedAmount > kMaxBufferedBytes)
    );
  }

  push(fragment: Fragment, init: Init): void {
    this.queue.push({ fragment, init });
    this.backlogBytes += fragment.data.length;
    this.pump();
  }

  /**
   * Sends what is queued followed by an end frame, then lets go of the socket
   * without retrying. Returns false if there was no open socket to send on.
   */
  end(reason: EndOfUpload_Reason): boolean {
    const ws = this.ws;
    const open = ws?.readyState === kOpen;
    if (open) {
      this.pump();
      ws!.send(
        toBinary(
          UploadFrameSchema,
          create(UploadFrameSchema, {
            frame: { case: "end", value: { reason } },
          }),
        ),
      );
    }
    this.release();
    ws?.close(1000);
    return open;
  }

  /** Lets go of the socket and forgets the backlog. */
  reset(): void {
    this.release();
    this.queue = [];
    this.backlogBytes = 0;
  }

  private release(): void {
    clearTimeout(this.timer);
    const ws = this.ws;
    if (ws) {
      ws.onopen = ws.onmessage = ws.onclose = null;
    }
    this.ws = undefined;
  }

  private open(): void {
    const old = this.ws;
    this.release();
    old?.close();
    const ws = this.socket(this.url!);
    ws.binaryType = "arraybuffer";
    this.ws = ws;
    this.sent = 0;
    this.sentInit = undefined;
    this.opened = false;
    ws.onopen = () => {
      this.opened = true;
      this.attempts = 0;
      this.pump();
    };
    ws.onmessage = (e) => this.onMessage(e.data);
    ws.onclose = (e) => this.onClose(e.code, e.reason);
  }

  private onClose(code: number, reason: string): void {
    this.ws = undefined;
    if (code === 1000 && reason === "finalized") {
      this.events.onDown("finalized", reason);
      return;
    }
    if (code === 1008) {
      this.events.onDown("rejected", reason);
      return;
    }
    if (this.opened) {
      this.events.onDrop();
    }
    const delay = kRetryDelaysMs[this.attempts];
    if (delay === undefined) {
      this.events.onDown("failed", `upload socket closed (${code})`);
      return;
    }
    this.attempts += 1;
    this.timer = setTimeout(() => this.open(), delay);
  }

  private onMessage(data: unknown): void {
    if (!(data instanceof ArrayBuffer)) {
      return;
    }
    const { frame } = fromBinary(UploadControlFrameSchema, new Uint8Array(data));
    if (frame.case === "keyframeRequest") {
      this.events.onKeyframeRequest(frame.value.reason);
    } else if (frame.case === "ack") {
      const upTo = Number(frame.value.sequence);
      const acked = this.queue.findIndex((q) => q.fragment.sequence > upTo);
      const n = acked < 0 ? this.queue.length : acked;
      for (const q of this.queue.splice(0, n)) {
        this.backlogBytes -= q.fragment.data.length;
      }
      this.sent = Math.max(0, this.sent - n);
    }
  }

  private pump(): void {
    const ws = this.ws;
    if (ws?.readyState !== kOpen) {
      return;
    }
    for (; this.sent < this.queue.length; this.sent++) {
      const { fragment, init } = this.queue[this.sent]!;
      if (init !== this.sentInit) {
        this.sentInit = init;
        ws.send(
          toBinary(
            UploadFrameSchema,
            create(UploadFrameSchema, {
              frame: {
                case: "init",
                value: { ...init, protocolVersion: kProtocolVersion },
              },
            }),
          ),
        );
      }
      const partCount = Math.max(
        1,
        Math.ceil(fragment.data.length / kMaxPartBytes),
      );
      for (let partIndex = 0; partIndex < partCount; partIndex++) {
        const head = partIndex === 0;
        ws.send(
          toBinary(
            UploadFrameSchema,
            create(UploadFrameSchema, {
              frame: {
                case: "fragment",
                value: {
                  sequence: BigInt(fragment.sequence),
                  partIndex,
                  partCount,
                  keyframe: head && fragment.keyframe,
                  durationMs: head ? fragment.durationMs : 0,
                  chunks: head ? fragment.chunks : [],
                  events: head ? fragment.events : [],
                  startMs: head ? BigInt(fragment.startMs) : 0n,
                  data: fragment.data.subarray(
                    partIndex * kMaxPartBytes,
                    (partIndex + 1) * kMaxPartBytes,
                  ),
                },
              },
            }),
          ),
        );
      }
    }
  }
}
