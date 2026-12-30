import 'dart:collection';

import 'package:flutter/rendering.dart';

import 'config.dart';

/// The masks currently in the render tree.
class MaskRegistry {
  static final instance = MaskRegistry();

  final _masks = <RenderPixeltraceMask>{};

  void add(RenderPixeltraceMask mask) => _masks.add(mask);

  void remove(RenderPixeltraceMask mask) => _masks.remove(mask);

  /// Appends to [into] the rectangle of every mask that is on screen, in
  /// physical pixels of its view.
  void collect(List<Rect> into) {
    for (final mask in _masks) {
      final rect = mask.paintedRect;
      if (rect != null) {
        into.add(rect);
      }
    }
  }
}

/// Where the masks have been recently.
///
/// Times are milliseconds on any one clock. A frame's positions stand until
/// the next frame is recorded, so the newest is kept however old it is, and
/// one older than the window still counts while it was current within it.
class MaskHistory {
  final MaskRegistry _registry;

  /// How far back [recent] reaches.
  Duration window;

  final _frames = Queue<({double atMs, List<Rect> rects})>();

  MaskHistory({MaskRegistry? registry, this.window = kDefaultMaskTrail})
    : _registry = registry ?? MaskRegistry.instance;

  /// Records where the masks are now. Call once per Flutter frame, after
  /// paint.
  void snapshot(double nowMs) {
    _prune(nowMs);
    final rects = <Rect>[];
    _registry.collect(rects);
    _frames.add((atMs: nowMs, rects: rects));
  }

  /// Every distinct rectangle a mask occupied within the window before
  /// [nowMs].
  Set<Rect> recent(double nowMs) {
    _prune(nowMs);
    return {for (final frame in _frames) ...frame.rects};
  }

  void _prune(double nowMs) {
    final cutoffMs = nowMs - window.inMicroseconds / 1000;
    while (_frames.length > 1 && _frames.elementAt(1).atMs <= cutoffMs) {
      _frames.removeFirst();
    }
  }
}

/// Marks the area of its child as one to black out of the recording. Paints
/// the child unchanged.
class RenderPixeltraceMask extends RenderProxyBox {
  final MaskRegistry _registry;

  RenderPixeltraceMask({MaskRegistry? registry, RenderBox? child})
    : _registry = registry ?? MaskRegistry.instance,
      super(child);

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _registry.add(this);
  }

  @override
  void detach() {
    _registry.remove(this);
    super.detach();
  }

  // The layer draws nothing. It exists because a layer is detached as soon as
  // any ancestor stops painting this subtree (an Offstage, a route covered by
  // an opaque one, zero opacity), which is the only cheap way to tell a mask
  // that is on screen from one that is merely laid out.
  @override
  void paint(PaintingContext context, Offset offset) {
    context.pushLayer(layer ??= ContainerLayer(), super.paint, offset);
  }

  /// This mask's bounding box in physical pixels of its view, or null if it
  /// was not painted in the latest frame.
  Rect? get paintedRect {
    final layer = this.layer;
    final root = owner?.rootNode;
    if (layer == null || !layer.attached || root is! RenderView) {
      return null;
    }
    if (size.isEmpty) {
      return null;
    }
    final logical = MatrixUtils.transformRect(
      getTransformTo(null),
      Offset.zero & size,
    );
    final ratio = root.configuration.devicePixelRatio;
    return Rect.fromLTRB(
      logical.left * ratio,
      logical.top * ratio,
      logical.right * ratio,
      logical.bottom * ratio,
    );
  }
}
