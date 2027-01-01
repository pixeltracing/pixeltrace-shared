import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

enum PointerEventKind { location, down, up, exit }

/// A point in the encoded frame, each coordinate from 0 to 1. [inside] is
/// false for a pointer outside the captured view, whose point is then the
/// nearest one on the view's edge.
typedef FramePoint = ({double x, double y, bool inside});

/// [atMs] is when the event happened, on the recorder's clock.
typedef PointerSink =
    void Function(PointerEventKind kind, double atMs, double x, double y);

/// Reports what the pointer does anywhere in the app, as points in the encoded
/// frame.
///
/// It listens on the global pointer route, not through a widget: the capture
/// covers the whole view, dialogs and overlays included, and those are not
/// under any widget of ours.
class PointerRecorder {
  /// Maps a position in physical pixels of its view to the encoded frame, or
  /// returns null while nothing is being captured.
  final FramePoint? Function(Offset physical) locate;

  /// The clock events are stamped with, in ms. It has to be the one video
  /// frames are stamped with.
  final double Function() nowMs;

  final PointerSink onEvent;

  /// The most locations reported per second. Zero or less reports none. Downs,
  /// ups and exits are reported regardless.
  int samplesPerSecond = 0;

  bool _running = false;

  /// Whether a location has been reported since the last exit.
  bool _visible = false;
  double _lastX = 0;
  double _lastY = 0;
  double _lastLocationMs = double.negativeInfinity;

  /// The newest location that arrived too soon after the last one reported.
  /// Without it the cursor would come to rest wherever the last report
  /// happened to fall, short of where the pointer stopped.
  ({FramePoint point, double atMs})? _held;
  Timer? _timer;

  PointerRecorder({
    required this.locate,
    required this.nowMs,
    required this.onEvent,
  });

  /// Idempotent.
  void start() {
    if (_running) {
      return;
    }
    _running = true;
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointerEvent);
  }

  /// Idempotent.
  void stop() {
    if (!_running) {
      return;
    }
    _running = false;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointerEvent);
    _timer?.cancel();
    _timer = null;
    _held = null;
    _visible = false;
    _lastLocationMs = double.negativeInfinity;
  }

  /// The pointer left the captured view. Flutter has no event for this, so the
  /// platform reports it.
  void exit() {
    if (!_running) {
      return;
    }
    _reportHeld();
    if (_visible) {
      _visible = false;
      onEvent(PointerEventKind.exit, nowMs(), 0, 0);
    }
  }

  void _onPointerEvent(PointerEvent event) {
    final PointerEventKind kind;
    switch (event) {
      case PointerDownEvent():
        kind = PointerEventKind.down;
      case PointerUpEvent() || PointerCancelEvent():
        kind = PointerEventKind.up;
      case PointerHoverEvent() || PointerMoveEvent():
        if (event.kind != PointerDeviceKind.mouse) {
          return;
        }
        kind = PointerEventKind.location;
      default:
        return;
    }

    final view = WidgetsBinding.instance.platformDispatcher.view(
      id: event.viewId,
    );
    final point = view == null
        ? null
        : locate(event.position * view.devicePixelRatio);
    if (point == null) {
      return;
    }

    final atMs = nowMs();
    if (kind != PointerEventKind.location) {
      _reportHeld();
      onEvent(kind, atMs, point.x, point.y);
    } else if (samplesPerSecond > 0 && point.inside) {
      final waitMs = _lastLocationMs + 1000 / samplesPerSecond - atMs;
      if (waitMs <= 0) {
        _reportLocation(point, atMs);
      } else {
        _held = (point: point, atMs: atMs);
        _timer ??= Timer(
          Duration(microseconds: (waitMs * 1000).ceil()),
          _reportHeld,
        );
      }
    }
  }

  void _reportHeld() {
    final held = _held;
    if (held != null) {
      _reportLocation(held.point, held.atMs);
    }
  }

  void _reportLocation(FramePoint point, double atMs) {
    _timer?.cancel();
    _timer = null;
    _held = null;
    if (_visible && point.x == _lastX && point.y == _lastY) {
      return;
    }
    _visible = true;
    _lastX = point.x;
    _lastY = point.y;
    _lastLocationMs = nowMs();
    onEvent(PointerEventKind.location, atMs, point.x, point.y);
  }
}
