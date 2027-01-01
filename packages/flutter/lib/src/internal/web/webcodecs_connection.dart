import 'dart:async';
import 'dart:js_interop';
import 'dart:ui' show Offset;

import 'package:pixeltrace_proto/pixeltrace/coord/v1/session.pb.dart';
import 'package:pixeltrace_proto/pixeltrace/types/v1/types.pb.dart';
import 'package:web/web.dart' as web;

import '../../video_source.dart';
import '../config.dart';
import '../connection.dart';
import '../errors.dart';
import '../fit.dart';
import '../pointer_recorder.dart';
import 'canvas_compositor.dart';
import 'capture_worker.dart';
import 'frame_pump.dart';
import 'session_rpc.dart';
import 'web_video_source.dart';

/// The single codec this path encodes with.
///
/// H.264 constrained baseline, level 3.1, deliberately the most permissive
/// profile that covers the encode size, because the probe is a support check
/// and not a negotiation. There is no codec ladder and no container switching:
/// a browser that cannot do this is one the WebCodecs path does not run on.
const _kCodec = 'avc1.42001f';

/// How long [WebcodecsConnection.close] waits for the worker to confirm it
/// delivered the end of the session before falling back to the rpc.
const _kEndTimeout = Duration(seconds: 3);

/// Minimum gap between attempts to start a session in place of one the server
/// finalized.
const _kRenewRetryMs = 5000;

/// A connection that encodes, muxes, and uploads from the client.
///
/// The page composites frames and hands them to a worker, which owns the
/// encoder, the muxer, and the upload socket.
///
/// A broken socket is not a failure. The worker keeps what the server has not
/// acknowledged and retries the socket itself, so
/// [PixeltraceConnectionState.failed] is reported only once that retry budget
/// is spent, or when the worker cannot continue at all. [reestablish] then
/// resumes the same session where it can and starts a new one where it cannot.
///
/// A session the server finalizes on its own (idle timeout, maximum duration)
/// is not a failure. The next frame, which is to say the next time the screen
/// changes, starts a new session; starting one at once would record a still
/// screen until the idle timeout fired again.
class WebcodecsConnection implements PixeltraceConnection {
  final PixeltraceServiceConfig config;
  final PixeltraceErrorSink sink;

  final _listeners = <PixeltraceConnectionCallback>{};
  late final SessionRpc _rpc = SessionRpc(config);

  bool _prepared = false;
  bool _disposed = false;

  CanvasCompositor? _compositor;
  FramePump? _pump;
  CaptureWorker? _worker;
  late final _pointer = PointerRecorder(
    locate: _locate,
    nowMs: () => web.window.performance.now(),
    onEvent: _onPointer,
  );
  int _fps = 0;
  PixeltraceMaskConfig _maskConfig = const PixeltraceMaskConfig();

  /// The session being recorded, or the last one recorded if [_ended].
  SessionId? _sessionId;

  /// Whether [_sessionId] is over and a new session has to replace it.
  bool _ended = false;

  /// The session [beaconClose] has already ended, so an unload seen on more
  /// than one channel ends it once.
  String? _beaconedSessionId;

  /// Firefox reports a closing tab as restorable, which the page-state
  /// dispatcher treats as a pause, so no unload ever reaches [beaconClose]
  /// from there. `beforeunload` fires either way.
  late final JSFunction _onBeforeUnload = ((web.Event _) => beaconClose()).toJS;

  /// The element whose `pointerleave` means the mouse left the captured view.
  web.Element? _leaveTarget;
  late final JSFunction _onPointerLeave = ((web.PointerEvent e) {
    if (e.pointerType == 'mouse') {
      _pointer.exit();
    }
  }).toJS;

  Future<void>? _renewal;
  double _renewNotBeforeMs = 0;

  /// Consecutive worker failures with nothing encoded in between.
  int _workerFailures = 0;

  Completer<bool>? _ending;

  @override
  String? get sessionId => _sessionId?.id;

  WebcodecsConnection(this.config, this.sink);

  /// Checks that the browser can encode what we are about to hand it.
  ///
  /// This talks to no server: there is nothing to negotiate before the upload
  /// socket opens. A browser without H.264 encode support fails here rather
  /// than silently recording nothing, and the failure is reported as well as
  /// thrown so it is measurable.
  @override
  Future<void> prepare() async {
    final web.VideoEncoderSupport support;
    try {
      support = await web.VideoEncoder.isConfigSupported(
        web.VideoEncoderConfig(
          codec: _kCodec,
          width: kDefaultEncodeWidth,
          height: kDefaultEncodeHeight,
        ),
      ).toDart;
    } catch (e, s) {
      sink.report(e, s);
      throw PixeltraceCaptureException(message: 'codec probe failed: $e');
    }

    if (!support.supported) {
      final e = PixeltraceCaptureException(
        message:
            'browser cannot encode $_kCodec at '
            '${kDefaultEncodeWidth}x$kDefaultEncodeHeight',
      );
      sink.report(e, StackTrace.current);
      throw e;
    }

    _prepared = true;
  }

  @override
  Future<void> establish(PixeltraceVideoSource source) async {
    assert(!_disposed, 'establish after dispose');
    if (!_prepared) {
      throw PixeltraceCaptureException(message: 'establish before prepare');
    }

    _notifyConnectionChange(PixeltraceConnectionState.connecting);

    final response = await _rpc.beginUpload();
    _sessionId = response.sessionId;
    _ended = false;
    _pointer.samplesPerSecond = response.limits.pointerSamplesPerSecond;
    web.window.addEventListener('beforeunload', _onBeforeUnload);

    try {
      _fps = _fpsOf(source);
      _maskConfig = _maskConfigOf(source);
      _startSession(response.uploadUrl);
      _startPump(source);
    } catch (_) {
      // The session exists server-side but has no media path, so finalize it
      // rather than leave it for the idle timeout.
      await close();
      rethrow;
    }

    log.fine('uploading ingest session ${response.sessionId.id}');
    _notifyConnectionChange(PixeltraceConnectionState.connected);
  }

  @override
  Future<void> reestablish(PixeltraceVideoSource source) async {
    final session = _sessionId;
    if (session == null) {
      return;
    }
    if (_workerFailures > 1) {
      throw PixeltraceCaptureException(
        message: 'the capture worker keeps failing',
      );
    }

    _stopPump();
    _fps = _fpsOf(source);
    _maskConfig = _maskConfigOf(source);

    // Unlike a first connect, a failure here must not finalize: it is the
    // recording being rejoined, and _sessionId still names it, so the caller
    // can attempt another resume.
    BeginUploadResponse? resumed;
    if (!_ended) {
      try {
        resumed = await _rpc.beginUpload(resume: session);
      } on SessionEnded {
        log.fine('ingest session ${session.id} ended; starting a new one');
        _ended = true;
      }
    }
    if (resumed != null) {
      _pointer.samplesPerSecond = resumed.limits.pointerSamplesPerSecond;
      _worker!.connect(resumed.uploadUrl);
    } else {
      await _renew();
    }

    _startPump(source);
    log.fine('resumed as ingest session ${_sessionId?.id}');
    _notifyConnectionChange(PixeltraceConnectionState.connected);
  }

  /// Points the compositor at a different canvas.
  ///
  /// This is the whole of a surface swap on this path. The encode size is
  /// fixed, so a differently sized replacement only changes the fit; the
  /// encoder never learns a swap happened, and there is nothing here that can
  /// fail the session.
  @override
  Future<void> swap(PixeltraceVideoSource source) async {
    final compositor = _compositor;
    if (compositor == null) {
      return;
    }
    compositor.source = _canvasOf(source);
    _watchLeave(compositor.source);
    // A capture-config change arrives as a swap too, so the ceiling rides along
    // with the canvas.
    _fps = _fpsOf(source);
    _maskConfig = _maskConfigOf(source);
    _pump?.fps = _fps;
    _pump?.maskConfig = _maskConfig;
  }

  @override
  Future<void> close() async {
    final session = _sessionId;
    if (session == null) {
      return;
    }

    _sessionId = null;
    log.fine('closing ingest session ${session.id}');
    _stopPump();

    final ended = _ended;
    _ended = false;
    if (!ended && !await _endWorker()) {
      // The worker could not say so on the socket, so say it over the rpc.
      // Whatever the worker had not delivered is lost.
      await _rpc.finishUpload(session);
    }
    _notifyConnectionChange(PixeltraceConnectionState.closed);
  }

  @override
  Future<void> pause() async {
    if (_sessionId == null) {
      return;
    }
    log.fine('pausing ingest session ${_sessionId!.id}');
    _stopPump();
    _worker?.pause();
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      assert(false, 'duplicate dispose');
      return;
    }
    _disposed = true;
    _listeners.clear();
    web.window.removeEventListener('beforeunload', _onBeforeUnload);
    await close();

    // close() stops the pump, but early-returns when nothing was established.
    // Nothing of ours may outlive dispose, so tear down unconditionally here.
    _pump?.dispose();
    _pump = null;
    _pointer.stop();
    _watchLeave(null);
    _compositor?.dispose();
    _compositor = null;
    _worker?.terminate();
    _worker = null;
  }

  /// Finalization on this path is an end frame on the upload socket, so the
  /// unload-safe version of it is asking the worker to send that frame without
  /// waiting on the encoder. There is no beacon endpoint.
  @override
  void beaconClose() {
    final session = _sessionId;
    if (session == null || _ended || _beaconedSessionId == session.id) {
      return;
    }
    _beaconedSessionId = session.id;
    _worker?.end(immediate: true);

    // The worker ends the session on its socket, but the browser may tear it
    // down before it gets to. Whichever reaches the server first wins.
    try {
      final body =
          'session_id=${Uri.encodeQueryComponent(session.id)}'
          '&site_key=${Uri.encodeQueryComponent(config.projectKey)}';
      web.window.navigator.sendBeacon(
        '${config.endpoint.replaceFirst(RegExp(r'/+$'), '')}'
        '/beacon/finish-upload',
        body.toJS,
      );
    } catch (_) {
      // Best effort, as the page is going away.
    }
  }

  @override
  void addListener(PixeltraceConnectionCallback cb) => _listeners.add(cb);

  @override
  void removeListener(PixeltraceConnectionCallback cb) => _listeners.remove(cb);

  /// Points the worker at a new session, creating the worker on first use.
  void _startSession(String uploadUrl) {
    final worker = _worker ??= CaptureWorker(
      url: config.workerUrl,
      onEvent: _onWorkerEvent,
    );
    worker.start(
      uploadUrl: uploadUrl,
      codec: _kCodec,
      width: kDefaultEncodeWidth,
      height: kDefaultEncodeHeight,
      fps: _fps,
    );
  }

  /// Replaces an ended session with a new one. Concurrent callers share one
  /// attempt.
  Future<void> _renew() => _renewal ??= () async {
    try {
      final response = await _rpc.beginUpload();
      if (_sessionId == null || _disposed) {
        // Closed while the rpc was in flight, so nothing will ever use it.
        await _rpc.finishUpload(response.sessionId);
        return;
      }
      _sessionId = response.sessionId;
      _ended = false;
      _pointer.samplesPerSecond = response.limits.pointerSamplesPerSecond;
      _startSession(response.uploadUrl);
      log.fine('uploading ingest session ${response.sessionId.id}');
    } finally {
      _renewal = null;
    }
  }();

  /// Asks the worker to finish the session, and reports whether it told the
  /// server so.
  Future<bool> _endWorker() async {
    final worker = _worker;
    if (worker == null) {
      return false;
    }
    final ending = _ending = Completer<bool>();
    worker.end(immediate: false);
    return ending.future.timeout(_kEndTimeout, onTimeout: () => false);
  }

  void _onWorkerEvent(CaptureWorkerEvent event) {
    switch (event) {
      case WorkerStats s:
        if (s.encoded > 0) {
          _workerFailures = 0;
        }
        if (s.encoded > 0 || s.skipped > 0) {
          log.fine(
            'encoded ${s.encoded} frames (${s.bytes} bytes), '
            'skipped ${s.skipped}',
          );
        }

      case WorkerEnded e:
        final ending = _ending;
        _ending = null;
        if (ending != null && !ending.isCompleted) {
          ending.complete(e.delivered);
        }

      case WorkerSessionFinalized():
        log.fine('ingest session ${_sessionId?.id} finalized by the server');
        _ended = true;

      case WorkerDisconnected():
        _notifyConnectionChange(PixeltraceConnectionState.failed);

      case WorkerFailed f:
        sink.report(
          PixeltraceCaptureException(message: f.message),
          StackTrace.current,
        );
        // A worker that failed may hold an encoder in any state, so the next
        // session gets a new one.
        _worker?.terminate();
        _worker = null;
        _workerFailures++;
        final session = _sessionId;
        if (session != null && !_ended) {
          _ended = true;
          unawaitedCatchErr(_rpc.finishUpload(session), sink: sink);
          _notifyConnectionChange(PixeltraceConnectionState.failed);
        }
    }
  }

  void _startPump(PixeltraceVideoSource source) {
    final compositor = _compositor ??= CanvasCompositor(
      width: kDefaultEncodeWidth,
      height: kDefaultEncodeHeight,
    );
    compositor.source = _canvasOf(source);

    final pump = _pump ??= FramePump(
      compositor: compositor,
      fps: _fps,
      onFrame: _onFrame,
      sink: sink,
    );
    pump.fps = _fps;
    pump.maskConfig = _maskConfig;
    pump.start();
    _watchLeave(compositor.source);
    _pointer.start();
  }

  void _stopPump() {
    _pump?.stop();
    _pointer.stop();
    _watchLeave(null);
    _compositor?.source = null;
  }

  FramePoint? _locate(Offset physical) {
    final canvas = _compositor?.source;
    if (canvas == null) {
      return null;
    }
    final fit = letterboxFit(
      srcWidth: canvas.width,
      srcHeight: canvas.height,
      dstWidth: kDefaultEncodeWidth,
      dstHeight: kDefaultEncodeHeight,
    );
    if (fit.isEmpty) {
      return null;
    }
    return pointInFit(
      fit,
      srcWidth: canvas.width,
      srcHeight: canvas.height,
      dstWidth: kDefaultEncodeWidth,
      dstHeight: kDefaultEncodeHeight,
      x: physical.dx,
      y: physical.dy,
    );
  }

  void _onPointer(PointerEventKind kind, double atMs, double x, double y) {
    if (!_ended) {
      _worker?.pointer(kind.name, atMs, x, y);
    }
  }

  /// Listens for the mouse leaving the view [canvas] is drawn in, in place of
  /// whatever was watched before.
  void _watchLeave(web.HTMLCanvasElement? canvas) {
    _leaveTarget?.removeEventListener('pointerleave', _onPointerLeave);
    _leaveTarget = canvas == null ? null : flutterViewOf(canvas);
    _leaveTarget?.addEventListener('pointerleave', _onPointerLeave);
  }

  void _onFrame(web.VideoFrame frame) {
    final worker = _worker;
    if (worker != null && !_ended) {
      worker.frame(frame);
      return;
    }
    frame.close();

    // The screen changed after the server finalized the session, so there is
    // something to record again.
    final nowMs = web.window.performance.now();
    if (_ended && _workerFailures <= 1 && nowMs >= _renewNotBeforeMs) {
      _renewNotBeforeMs = nowMs + _kRenewRetryMs;
      unawaitedCatchErr(_renew(), sink: sink);
    }
  }

  void _notifyConnectionChange(PixeltraceConnectionState state) {
    log.fine('ingest connection -> $state');
    for (final f in _listeners.toList()) {
      try {
        f(state);
      } catch (e, s) {
        sink.report(e, s);
      }
    }
  }

  static web.HTMLCanvasElement _canvasOf(PixeltraceVideoSource source) {
    if (source is! WebVideoSource) {
      throw PixeltraceCaptureException(
        message: 'expected a web video source, got ${source.runtimeType}',
      );
    }
    return source.canvas;
  }

  static int _fpsOf(PixeltraceVideoSource source) =>
      source is WebVideoSource ? source.fps : 0;

  static PixeltraceMaskConfig _maskConfigOf(PixeltraceVideoSource source) =>
      source is WebVideoSource
      ? source.maskConfig
      : const PixeltraceMaskConfig();
}
