/// <reference lib="webworker" />
import {
  EndOfUpload_Reason,
  KeyframeRequest_Reason,
} from "@pixeltrace/schema/pixeltrace/coord/v1/upload_pb.js";
import { EventQueue, type PointerKind } from "./events.js";
import { Fragmenter, kFragmentUs, type Fragment } from "./fragmenter.js";
import { initSegment } from "./mp4.js";
import { Uplink, type DownReason, type Init } from "./uplink.js";

const kBitrate = 4_000_000;
const kMaxFramerate = 30;
const kMaxEncodeQueue = 2;

const kKeyframeGapUs = 10_000_000;
const kMinStepUs = 1000;

const kTimerMs = 50;
const kSettleMs = 250;
const kTickMs = 5000;

// While someone watches live, video is cut finer, so that less of it is held
// back here before the viewer can have it. Nobody watching pays for that.
const kWatchedMs = 15_000;
const kWatchedTickMs = 500;
const kWatchedFragmentUs = 500_000;
const kStatsMs = 5000;

interface StartMessage {
  type: "start";
  uploadUrl: string;
  codec: string;
  width: number;
  height: number;
  fps: number;
  /** The page's `performance.timeOrigin`, which frame timestamps count from. */
  timeOrigin: number;
}

type Message =
  | StartMessage
  | { type: "connect"; uploadUrl: string }
  | { type: "frame"; frame: VideoFrame }
  /** `atMs` is the page's `performance.now()` when it happened. */
  | { type: "pointer"; kind: PointerKind; atMs: number; x: number; y: number }
  | { type: "pause" }
  | { type: "end"; immediate?: boolean };

function post(message: object): void {
  self.postMessage(message);
}

/** One upload session's encoder, timeline and socket. */
class Capture {
  private readonly fragmenter = new Fragmenter();
  private readonly events = new EventQueue();
  private readonly uplink: Uplink;
  private encoder?: VideoEncoder;
  private init?: Init;

  /** The newest frame from the page, kept so a tick can encode it again. */
  private last?: VideoFrame;
  /** Whether `last` was skipped under load and still needs encoding. */
  private lastSkipped = false;

  /** Subtracted from the page clock to get media time. */
  private offsetUs = 0;
  /** Set when the next frame must land exactly where the timeline ends. */
  private rebase = true;
  private lastPtsUs = -kMinStepUs;

  private wantKey = true;
  /** Whether a keyframe has come out since the socket was last (re)opened. */
  private keyedSinceConnect = false;
  private keyInFlightUs?: number;
  private keyTick = false;
  private lastKeyUs = 0;
  private keyBytes = 0;
  private deltaBytes = 0;

  private readonly ticks = new Set<number>();
  /** Whether a tick has closed out the last burst of real frames. */
  private settled = true;
  private lastActivityMs = 0;
  private watchedUntilMs = 0;

  private paused = false;
  private ended = false;

  private encoded = 0;
  private skipped = 0;
  private bytes = 0;

  constructor(private readonly config: StartMessage) {
    this.uplink = new Uplink({
      onKeyframeRequest: (reason) => {
        // Every connect is greeted with this request, and by then the
        // keyframe made on our own account below is usually already out.
        if (
          reason === KeyframeRequest_Reason.PUBLISHER_RESUMED &&
          this.keyedSinceConnect
        ) {
          return;
        }
        // The server repeats this request for as long as a viewer stays.
        if (reason === KeyframeRequest_Reason.VIEWER_JOINED) {
          this.watchedUntilMs = performance.now() + kWatchedMs;
        }
        this.wantKey = true;
        this.keyTick = true;
      },
      onDrop: () => this.wantKeyForConnect(),
      onDown: (reason, detail) => this.down(reason, detail),
    });
  }

  async start(): Promise<void> {
    const base: VideoEncoderConfig = {
      codec: this.config.codec,
      width: this.config.width,
      height: this.config.height,
      bitrate: kBitrate,
      bitrateMode: "variable",
      framerate: Math.min(this.config.fps || kMaxFramerate, kMaxFramerate),
      avc: { format: "avc" },
    };
    // Realtime keeps the encoder from holding frames back, which matters when
    // the next frame is a tick seconds away. Firefox cannot do it for H.264.
    let config: VideoEncoderConfig | undefined;
    for (const candidate of [{ ...base, latencyMode: "realtime" }, base]) {
      if (await canEncode(candidate as VideoEncoderConfig)) {
        config = candidate as VideoEncoderConfig;
        break;
      }
    }
    if (!config) {
      throw new Error(`encoder cannot encode ${JSON.stringify(base)}`);
    }
    const encoder = new VideoEncoder({
      output: (chunk, metadata) => this.onChunk(chunk, metadata),
      error: (e) => this.fail(`encoder: ${e.message}`),
    });
    encoder.configure(config);
    this.encoder = encoder;
    this.lastActivityMs = performance.now();
    this.uplink.connect(this.config.uploadUrl);
  }

  connect(uploadUrl: string): void {
    // Only a pause ended the timeline; after a failed socket the fragments
    // made meanwhile are still queued and simply continue.
    if (this.paused) {
      this.wantKeyForConnect();
    }
    this.paused = false;
    this.lastActivityMs = performance.now();
    this.uplink.connect(uploadUrl);
  }

  onFrame(frame: VideoFrame): void {
    if (this.paused || this.ended) {
      frame.close();
      return;
    }
    this.last?.close();
    this.last = frame;
    // A frame that cannot be encoded now is kept, not lost: the timer encodes
    // the newest one once it can. That covers the page's first frame, which
    // usually arrives before the encoder is configured, and on a still screen
    // is the only one there will be.
    if (!this.encoder || this.busy()) {
      this.lastSkipped = true;
      this.skipped += 1;
      return;
    }
    this.encode(frame.timestamp, false);
  }

  onPointer(kind: PointerKind, atMs: number, x: number, y: number): void {
    if (this.paused || this.ended) {
      return;
    }
    this.events.push({ clockUs: Math.round(atMs * 1000), kind, x, y });
  }

  /**
   * Drives everything that must happen when no frame arrives: catching up on a
   * frame skipped under load, and the tick frames that close out a burst and
   * then keep a still picture's timeline moving.
   */
  onTimer(): void {
    const encoder = this.encoder;
    if (!encoder || this.paused || this.ended || !this.last) {
      return;
    }
    if (encoder.encodeQueueSize > 0) {
      return;
    }
    if (this.lastSkipped) {
      if (!this.uplink.congested) {
        this.encode(this.clockUs(), false);
      }
      return;
    }
    const idleMs = performance.now() - this.lastActivityMs;
    const tickMs = this.watched ? kWatchedTickMs : kTickMs;
    if (this.keyTick || idleMs >= (this.settled ? tickMs : kSettleMs)) {
      this.encode(this.clockUs(), true);
    }
  }

  async pause(): Promise<void> {
    if (this.paused || this.ended) {
      return;
    }
    this.paused = true;
    await this.closeOut(false);
    // A resume that arrived while the encoder drained already owns the socket.
    if (this.paused) {
      this.uplink.end(EndOfUpload_Reason.PAGE_HIDDEN);
    }
  }

  /** Returns whether the server was told the session is complete. */
  async end(immediate: boolean): Promise<boolean> {
    if (this.ended) {
      return true;
    }
    this.ended = true;
    await this.closeOut(immediate);
    const delivered = this.uplink.end(EndOfUpload_Reason.COMPLETE);
    this.dispose();
    return delivered;
  }

  dispose(): void {
    this.ended = true;
    this.uplink.reset();
    if (this.encoder?.state !== "closed") {
      this.encoder?.close();
    }
    this.encoder = undefined;
    this.last?.close();
    this.last = undefined;
  }

  stats(): object {
    const s = { encoded: this.encoded, skipped: this.skipped, bytes: this.bytes };
    this.encoded = this.skipped = this.bytes = 0;
    return s;
  }

  /**
   * Whatever is recorded while the socket is away should start on a keyframe,
   * so that a seek into it has somewhere to land.
   */
  private wantKeyForConnect(): void {
    this.wantKey = true;
    this.keyedSinceConnect = false;
  }

  /** Now, on the clock the page stamps frames with, in us. */
  private clockUs(): number {
    return Math.round(
      (performance.timeOrigin + performance.now() - this.config.timeOrigin) *
        1000,
    );
  }

  private get watched(): boolean {
    return performance.now() < this.watchedUntilMs;
  }

  private busy(): boolean {
    return (
      this.encoder!.encodeQueueSize >= kMaxEncodeQueue || this.uplink.congested
    );
  }

  private encode(clockUs: number, tick: boolean): void {
    if (this.rebase) {
      this.rebase = false;
      this.offsetUs = clockUs - this.fragmenter.endUs;
    }
    const ptsUs = Math.max(
      clockUs - this.offsetUs,
      this.lastPtsUs + kMinStepUs,
    );
    this.lastPtsUs = ptsUs;

    // A keyframe is due on request, or once the picture has changed by a
    // keyframe's worth since the last one. The second rule is what the
    // server's idle detection reads back out of the recording.
    const due =
      !tick &&
      ptsUs - this.lastKeyUs >= kKeyframeGapUs &&
      this.deltaBytes >= this.keyBytes;
    const keyFrame =
      (this.wantKey || due) && this.keyInFlightUs === undefined;
    if (keyFrame) {
      this.keyInFlightUs = ptsUs;
    }
    if (tick) {
      this.ticks.add(ptsUs);
    }
    this.keyTick = false;
    this.lastSkipped = false;
    this.lastActivityMs = performance.now();

    const frame = new VideoFrame(this.last!, { timestamp: ptsUs });
    try {
      this.encoder!.encode(frame, { keyFrame });
    } finally {
      frame.close();
    }
  }

  private onChunk(
    chunk: EncodedVideoChunk,
    metadata?: EncodedVideoChunkMetadata,
  ): void {
    if (this.ended) {
      return;
    }
    const ptsUs = chunk.timestamp;
    const keyframe = chunk.type === "key";
    const data = new Uint8Array(chunk.byteLength);
    chunk.copyTo(data);

    const description = metadata?.decoderConfig?.description;
    if (description) {
      this.init = {
        data: initSegment(
          this.config.width,
          this.config.height,
          ArrayBuffer.isView(description)
            ? new Uint8Array(
                description.buffer,
                description.byteOffset,
                description.byteLength,
              )
            : new Uint8Array(description),
        ),
        codecs: metadata.decoderConfig!.codec,
        width: this.config.width,
        height: this.config.height,
      };
    }
    if (!this.init) {
      this.fail("encoder produced a chunk before its decoder config");
      return;
    }

    // The encoder may drop a frame, so a requested keyframe only counts once
    // one actually comes out.
    if (this.keyInFlightUs !== undefined && ptsUs >= this.keyInFlightUs) {
      this.keyInFlightUs = undefined;
    }
    if (keyframe) {
      this.wantKey = false;
      this.keyedSinceConnect = true;
      this.lastKeyUs = ptsUs;
      this.keyBytes = data.length;
      this.deltaBytes = 0;
    } else {
      this.deltaBytes += data.length;
    }

    const tick = this.ticks.delete(ptsUs);
    for (const t of this.ticks) {
      if (t < ptsUs) {
        this.ticks.delete(t);
      }
    }
    // A keyframe made for a joining viewer must not wait a whole tick interval
    // for the chunk that completes it.
    this.settled = tick && !keyframe;
    this.lastActivityMs = performance.now();
    this.encoded += 1;
    this.bytes += data.length;

    this.fragmenter.spanUs = this.watched ? kWatchedFragmentUs : kFragmentUs;
    const fragment = this.fragmenter.push({ ptsUs, data, keyframe }, tick);
    if (fragment) {
      this.ship(fragment, this.init);
    }
  }

  private ship(fragment: Fragment, init: Init): void {
    fragment.events = this.events.take(
      this.offsetUs,
      fragment.startMs,
      this.fragmenter.endUs,
    );
    this.uplink.push(fragment, init);
  }

  /** Emits everything encoded so far and leaves the timeline ready to resume. */
  private async closeOut(immediate: boolean): Promise<void> {
    if (!immediate && this.encoder?.state === "configured") {
      try {
        await this.encoder.flush();
      } catch {
        // The encoder was torn down under us; emit what already came out.
      }
    }
    const endUs = Math.max(
      this.clockUs() - this.offsetUs,
      this.lastPtsUs + kMinStepUs,
    );
    const fragment = this.fragmenter.close(endUs);
    if (fragment && this.init) {
      this.ship(fragment, this.init);
    }
    // The timeline stops here, so nothing later could carry what is left.
    this.events.clear();
    this.lastPtsUs = endUs - kMinStepUs;
    this.rebase = true;
    this.settled = true;
    this.keyInFlightUs = undefined;
    this.ticks.clear();
  }

  private down(reason: DownReason, detail: string): void {
    if (reason === "failed") {
      post({ type: "disconnected", message: detail });
      return;
    }
    this.dispose();
    post(
      reason === "finalized"
        ? { type: "finalized" }
        : { type: "failed", message: `upload rejected: ${detail}` },
    );
  }

  private fail(message: string): void {
    if (this.ended) {
      return;
    }
    this.dispose();
    post({ type: "failed", message });
  }
}

/**
 * Whether the encoder really produces output for `config`, found by encoding
 * one blank frame. `isConfigSupported` is not enough: Firefox answers true and
 * accepts `configure` for settings it then refuses at the first encode.
 */
async function canEncode(config: VideoEncoderConfig): Promise<boolean> {
  try {
    if (!(await VideoEncoder.isConfigSupported(config)).supported) {
      return false;
    }
  } catch {
    return false;
  }
  let encoder: VideoEncoder | undefined;
  const ok = await new Promise<boolean>((resolve) => {
    try {
      encoder = new VideoEncoder({
        output: () => resolve(true),
        error: () => resolve(false),
      });
      encoder.configure(config);
      const canvas = new OffscreenCanvas(config.width, config.height);
      canvas.getContext("2d")!.fillRect(0, 0, config.width, config.height);
      const frame = new VideoFrame(canvas, { timestamp: 0 });
      encoder.encode(frame, { keyFrame: true });
      frame.close();
      // Output arrives before a flush settles, so reaching here means none.
      encoder.flush().then(
        () => resolve(false),
        () => resolve(false),
      );
    } catch {
      resolve(false);
    }
  });
  if (encoder && encoder.state !== "closed") {
    encoder.close();
  }
  return ok;
}

let capture: Capture | undefined;

self.onmessage = (e: MessageEvent<Message>) => {
  const m = e.data;
  switch (m.type) {
    case "start": {
      capture?.dispose();
      const started = new Capture(m);
      capture = started;
      started.start().catch((err) => {
        started.dispose();
        post({ type: "failed", message: String(err) });
      });
      return;
    }
    case "connect":
      capture?.connect(m.uploadUrl);
      return;
    case "frame":
      if (capture) {
        capture.onFrame(m.frame);
      } else {
        m.frame.close();
      }
      return;
    case "pointer":
      capture?.onPointer(m.kind, m.atMs, m.x, m.y);
      return;
    case "pause":
      void capture?.pause();
      return;
    case "end": {
      const ending = capture;
      capture = undefined;
      void (ending?.end(m.immediate ?? false) ?? Promise.resolve(false)).then(
        (delivered) => post({ type: "ended", delivered }),
      );
      return;
    }
  }
};

setInterval(() => capture?.onTimer(), kTimerMs);
setInterval(() => {
  if (capture) {
    post({ type: "stats", ...capture.stats() });
  }
}, kStatsMs);
