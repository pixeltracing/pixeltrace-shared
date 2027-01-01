import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:web/web.dart' as web;

const _kBundledWorker = 'packages/pixeltrace_flutter/assets/capture_worker.js';

/// What the capture worker reports back.
sealed class CaptureWorkerEvent {
  const CaptureWorkerEvent();
}

/// The upload socket ran out of retries. The session is still open server-side
/// and the worker still holds what it has not delivered; [CaptureWorker.connect]
/// resumes it.
class WorkerDisconnected extends CaptureWorkerEvent {
  const WorkerDisconnected();
}

/// The server finalized the session, so there is nothing left to upload to.
class WorkerSessionFinalized extends CaptureWorkerEvent {
  const WorkerSessionFinalized();
}

/// The worker cannot continue this session at all.
class WorkerFailed extends CaptureWorkerEvent {
  final String message;
  const WorkerFailed(this.message);
}

/// The answer to [CaptureWorker.end].
class WorkerEnded extends CaptureWorkerEvent {
  /// Whether the server was told the session is complete.
  final bool delivered;
  const WorkerEnded({required this.delivered});
}

class WorkerStats extends CaptureWorkerEvent {
  final int encoded;
  final int skipped;
  final int bytes;
  const WorkerStats({
    required this.encoded,
    required this.skipped,
    required this.bytes,
  });
}

/// The worker that encodes, muxes, and uploads, built from
/// `packages/js/capture-worker`.
class CaptureWorker {
  final web.Worker _worker;
  final void Function(CaptureWorkerEvent event) onEvent;

  /// [url] overrides where the worker script is loaded from; null loads the
  /// copy bundled with this package.
  CaptureWorker({String? url, required this.onEvent})
    : _worker = web.Worker(
        (url ?? ui_web.assetManager.getAssetUrl(_kBundledWorker)).toJS,
      ) {
    _worker.onmessage = ((web.MessageEvent e) {
      final event = _decode(e.data as _Event);
      if (event != null) {
        onEvent(event);
      }
    }).toJS;
    // Fires when the script fails to load as well as for an uncaught error.
    _worker.onerror = ((web.Event e) {
      onEvent(const WorkerFailed('capture worker failed to run'));
    }).toJS;
  }

  /// Begins a session, discarding whatever the worker held for a previous one.
  void start({
    required String uploadUrl,
    required String codec,
    required int width,
    required int height,
    required int fps,
  }) {
    _worker.postMessage(
      _Message(
        type: 'start',
        uploadUrl: uploadUrl,
        codec: codec,
        width: width,
        height: height,
        fps: fps,
        timeOrigin: web.window.performance.timeOrigin,
      ),
    );
  }

  /// Reopens the upload socket of the current session.
  void connect(String uploadUrl) {
    _worker.postMessage(_Message(type: 'connect', uploadUrl: uploadUrl));
  }

  /// Hands [frame] to the worker, which closes it.
  void frame(web.VideoFrame frame) {
    _worker.postMessage(
      _Message(type: 'frame', frame: frame),
      [frame].toJS,
    );
  }

  /// Something the pointer did, at [atMs] on the page's `performance.now()`
  /// clock. [kind] is one of the worker's pointer kinds.
  void pointer(String kind, double atMs, double x, double y) {
    _worker.postMessage(
      _Message(type: 'pointer', kind: kind, atMs: atMs, x: x, y: y),
    );
  }

  /// Flushes and lets go of the socket, leaving the session open to resume.
  void pause() {
    _worker.postMessage(_Message(type: 'pause'));
  }

  /// Finishes the session; a [WorkerEnded] follows. [immediate] skips draining
  /// the encoder, for when the page may not live long enough to wait.
  void end({required bool immediate}) {
    _worker.postMessage(_Message(type: 'end', immediate: immediate));
  }

  void terminate() => _worker.terminate();

  static CaptureWorkerEvent? _decode(_Event e) => switch (e.type) {
    'disconnected' => const WorkerDisconnected(),
    'finalized' => const WorkerSessionFinalized(),
    'failed' => WorkerFailed(e.message ?? ''),
    'ended' => WorkerEnded(delivered: e.delivered ?? false),
    'stats' => WorkerStats(
      encoded: e.encoded ?? 0,
      skipped: e.skipped ?? 0,
      bytes: e.bytes ?? 0,
    ),
    _ => null,
  };
}

extension type _Message._(JSObject _) implements JSObject {
  external factory _Message({
    required String type,
    String uploadUrl,
    String codec,
    int width,
    int height,
    int fps,
    double timeOrigin,
    web.VideoFrame frame,
    bool immediate,
    String kind,
    double atMs,
    double x,
    double y,
  });
}

extension type _Event._(JSObject _) implements JSObject {
  external String get type;
  external String? get message;
  external bool? get delivered;
  external int? get encoded;
  external int? get skipped;
  external int? get bytes;
}
