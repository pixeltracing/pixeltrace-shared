import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import 'config.dart';
import 'mask_shape.dart';

/// The masks currently in the render tree.
class MaskRegistry {
  static final instance = MaskRegistry();

  final _masks = <RenderPixeltraceMask>{};

  void add(RenderPixeltraceMask mask) => _masks.add(mask);

  void remove(RenderPixeltraceMask mask) => _masks.remove(mask);

  /// Appends to [into] the outline of every mask that is on screen.
  void collect(List<MaskOutline> into) {
    for (final mask in _masks) {
      final outline = mask.paintedOutline;
      if (outline != null) {
        into.add(outline);
      }
    }
  }
}

/// Where one mask is and what it is filled with: its outline in its own
/// coordinates, and the affine transform taking those to physical pixels of
/// its view. The six numbers are
/// named and ordered as a canvas 2D transform's are, so (x, y) lands at
/// (a*x + c*y + e, b*x + d*y + f).
@immutable
class MaskOutline {
  final RRect shape;
  final double a, b, c, d, e, f;
  final Color color;

  const MaskOutline(
    this.shape, {
    this.color = kDefaultMaskColor,
    this.a = 1,
    this.b = 0,
    this.c = 0,
    this.d = 1,
    this.e = 0,
    this.f = 0,
  });

  /// A plain rectangle already in physical pixels.
  MaskOutline.rect(Rect rect, {Color color = kDefaultMaskColor})
    : this(RRect.fromRectAndRadius(rect, Radius.zero), color: color);

  @override
  bool operator ==(Object other) =>
      other is MaskOutline &&
      shape == other.shape &&
      color == other.color &&
      a == other.a &&
      b == other.b &&
      c == other.c &&
      d == other.d &&
      e == other.e &&
      f == other.f;

  @override
  int get hashCode => Object.hash(shape, color, a, b, c, d, e, f);

  @override
  String toString() => 'MaskOutline($shape, $color, $a, $b, $c, $d, $e, $f)';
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

  final _frames = Queue<({double atMs, List<MaskOutline> outlines})>();

  MaskHistory({MaskRegistry? registry, this.window = kDefaultMaskTrail})
    : _registry = registry ?? MaskRegistry.instance;

  /// Records where the masks are now. Call once per Flutter frame, after
  /// paint.
  void snapshot(double nowMs) {
    _prune(nowMs);
    final outlines = <MaskOutline>[];
    _registry.collect(outlines);
    _frames.add((atMs: nowMs, outlines: outlines));
  }

  /// Every distinct outline a mask had within the window before [nowMs].
  Set<MaskOutline> recent(double nowMs) {
    _prune(nowMs);
    return {for (final frame in _frames) ...frame.outlines};
  }

  void _prune(double nowMs) {
    final cutoffMs = nowMs - window.inMicroseconds / 1000;
    while (_frames.length > 1 && _frames.elementAt(1).atMs <= cutoffMs) {
      _frames.removeFirst();
    }
  }
}

/// Marks the area of its child as one to cover in the recording. Paints
/// the child unchanged.
class RenderPixeltraceMask extends RenderProxyBox {
  final MaskRegistry _registry;

  // Setting these schedules nothing: they are only read when the masks are
  // collected after a frame, and the rebuild that changes one is a frame.
  PixeltraceMaskShape shape;
  Color color;

  RenderPixeltraceMask({
    MaskRegistry? registry,
    this.shape = const PixeltraceRectangleMaskShape(),
    this.color = kDefaultMaskColor,
    RenderBox? child,
  }) : _registry = registry ?? MaskRegistry.instance,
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

  /// Where this mask is, or null if it was not painted in the latest frame.
  MaskOutline? get paintedOutline {
    final layer = this.layer;
    final root = owner?.rootNode;
    if (layer == null || !layer.attached || root is! RenderView) {
      return null;
    }
    if (size.isEmpty) {
      return null;
    }
    final transform = getTransformTo(null);
    final ratio = root.configuration.devicePixelRatio;
    final m = transform.storage;
    // Perspective is not affine, so the shape cannot be carried through it.
    // The bounding box of the projected child covers it instead.
    if (m[3] != 0 || m[7] != 0 || m[15] != 1) {
      final logical = MatrixUtils.transformRect(transform, Offset.zero & size);
      return MaskOutline.rect(
        Rect.fromLTRB(
          logical.left * ratio,
          logical.top * ratio,
          logical.right * ratio,
          logical.bottom * ratio,
        ),
        color: color,
      );
    }
    return MaskOutline(
      maskShapeOutline(shape, size),
      color: color,
      a: m[0] * ratio,
      b: m[1] * ratio,
      c: m[4] * ratio,
      d: m[5] * ratio,
      e: m[12] * ratio,
      f: m[13] * ratio,
    );
  }
}
