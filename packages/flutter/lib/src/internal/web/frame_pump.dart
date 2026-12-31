import 'dart:js_interop';

import 'package:flutter/scheduler.dart';
import 'package:web/web.dart' as web;

import '../config.dart';
import '../errors.dart';
import '../frame_pacer.dart';
import '../mask_registry.dart';
import 'canvas_compositor.dart';

/// Composites and emits frames, driven by Flutter's frames and paced by
/// `requestAnimationFrame`.
///
/// Two signals, doing two different jobs:
///
/// - **Flutter's frame** says the screen changed. It is the activity signal, so
///   a static screen costs nothing: the pump does no work at all between
///   Flutter frames.
/// - **`requestAnimationFrame`** says when it is legal to read Flutter's
///   canvas. This is not a stylistic choice. Flutter paints through WebGL with
///   an ordinary `preserveDrawingBuffer: false` context, so the browser
///   discards the drawing buffer once it has composited, and both Chromium and
///   WebKit do. Reading at the start of an animation frame returns pixels on
///   every engine; reading from a later task returns a transparent rectangle on
///   WebKit — with no exception and no failed `VideoFrame`, just blank video.
///   A post-frame-callback pump therefore works on Chromium and silently
///   records nothing everywhere else, which is exactly what the spike found.
///
/// See `docs/spike-drawimage-findings.md`.
class FramePump {
  /// Ceiling on composites per second. Flutter can produce 60 or 120 frames a
  /// second during an animation; frames over the ceiling are skipped, which
  /// costs nothing because skipping means not compositing at all.
  ///
  /// Mutable, because the host can change its capture rate mid-session. Zero or
  /// less means no ceiling.
  int fps;

  set maskConfig(PixeltraceMaskConfig value) {
    _masks.window = value.trail;
    _masks.clipToVisible = value.clipToVisible;
  }

  final CanvasCompositor compositor;

  /// Receives each composited frame, and owns it from that moment: it must
  /// transfer the frame to the worker or close it.
  final void Function(web.VideoFrame frame) onFrame;

  final PixeltraceErrorSink sink;

  /// Whether the pump is doing work. The persistent frame callback below can
  /// never be unregistered, so this flag is what actually stops the pump.
  bool _running = false;

  bool _disposed = false;

  /// Whether the persistent frame callback has been registered. Flutter has no
  /// API to remove one, so it is registered once, lazily, and left in place for
  /// the life of the binding. It reads as a leak otherwise: it is not, because
  /// its body does nothing at all while [_running] is false.
  bool _frameCallbackRegistered = false;

  /// Whether Flutter has rasterized something we have not composited yet.
  bool _dirty = false;

  /// Handle of the animation-frame callback in flight, or null if none is.
  int? _rafHandle;

  final _pacer = FramePacer();

  final _masks = MaskHistory();

  /// Whether the next Flutter frame is one this pump asked for only to repaint
  /// for a pending composite, and so must not itself ask for another.
  bool _echoFrame = false;

  FramePump({
    required this.compositor,
    required this.fps,
    required this.onFrame,
    required this.sink,
  });

  /// Starts compositing. Idempotent.
  void start() {
    assert(!_disposed, 'start after dispose');
    if (_running) {
      return;
    }
    _running = true;
    _pacer.reset();
    // The first composite must not depend on a Flutter frame arriving before
    // it to learn where the masks are.
    _masks.snapshot(web.window.performance.now());

    if (!_frameCallbackRegistered) {
      _frameCallbackRegistered = true;
      SchedulerBinding.instance.addPersistentFrameCallback(_onFlutterFrame);
    }

    // Composite once up front rather than waiting on a Flutter frame that a
    // static screen may never produce.
    _dirty = true;
    _scheduleComposite();
  }

  /// Stops compositing, keeping the pump reusable. Idempotent.
  void stop() {
    if (!_running) {
      return;
    }
    _running = false;
    _dirty = false;
    _echoFrame = false;
    final handle = _rafHandle;
    if (handle != null) {
      web.window.cancelAnimationFrame(handle);
      _rafHandle = null;
    }
  }

  void dispose() {
    if (_disposed) {
      assert(false, 'duplicate dispose');
      return;
    }
    _disposed = true;
    stop();
  }

  /// Flutter rasterized a frame. Note it and ask for an animation frame; the
  /// composite itself has to happen in that callback, not here.
  ///
  /// This runs on every Flutter frame for the life of the binding, so it stays
  /// as short as it looks.
  ///
  /// Persistent callbacks run in registration order and the renderer's is
  /// registered first, so layout and paint for this frame are done by now.
  void _onFlutterFrame(Duration _) {
    if (!_running) {
      return;
    }
    _masks.snapshot(web.window.performance.now());
    if (_echoFrame) {
      _echoFrame = false;
      return;
    }
    _dirty = true;
    _scheduleComposite();
  }

  /// Asks for the animation frame the composite runs in, and makes sure
  /// Flutter paints in that same animation frame.
  ///
  /// The composite reads the canvas one animation frame after Flutter painted
  /// it. While Flutter keeps painting, that read finds pixels. After the last
  /// frame of a burst, or a single isolated frame, nothing repaints, and
  /// Firefox on macOS has by then discarded the drawing buffer: the read comes
  /// back blank and the recording shows black until the screen next changes.
  /// So when no Flutter frame is due, one is requested to repaint the unchanged
  /// scene for the read.
  void _scheduleComposite() {
    if (_rafHandle != null) {
      return;
    }
    final scheduler = SchedulerBinding.instance;
    if (!scheduler.hasScheduledFrame) {
      _echoFrame = true;
      scheduler.scheduleFrame();
    }
    _rafHandle = web.window.requestAnimationFrame(_onAnimationFrame.toJS);
  }

  /// Composites the current canvas.
  ///
  /// **Every step below runs inside this callback body.** Not in a microtask it
  /// schedules, not after an `await`, not on a timer. Defer any part of it and
  /// WebKit reads a cleared drawing buffer and emits blank video.
  void _onAnimationFrame(double _) {
    _rafHandle = null;
    if (!_running || !_dirty) {
      // Nothing new to draw. The loop stops here and the next Flutter frame
      // restarts it, so a screen at rest costs nothing.
      return;
    }

    final nowMs = web.window.performance.now();
    if (!_pacer.take(nowMs, fps)) {
      // Over the frame-rate ceiling. Stay dirty and try again next animation
      // frame; no composite happens, which is the whole point of skipping.
      _scheduleComposite();
      return;
    }

    _dirty = false;

    final web.VideoFrame? frame;
    try {
      frame = compositor.composite(
        (nowMs * 1000).round(),
        masks: _masks.recent(nowMs),
      );
    } catch (e, s) {
      // A composite that throws must not take the pump down with it: the next
      // Flutter frame gets another attempt.
      sink.report(e, s);
      return;
    }
    if (frame == null) {
      return;
    }

    try {
      // onFrame owns the frame from here, including closing it.
      onFrame(frame);
    } catch (e, s) {
      // It threw before it could transfer or close, so the frame is ours again
      // and it holds a GPU allocation until something releases it.
      try {
        frame.close();
      } catch (_) {
        // Already transferred or closed; nothing left to release.
      }
      sink.report(e, s);
    }
  }
}
