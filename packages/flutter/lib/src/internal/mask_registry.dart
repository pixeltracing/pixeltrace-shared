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

  /// Appends to [into] every mask that is on screen. [config] applies to the
  /// masks that have no override.
  void collect(
    List<CollectedMask> into, [
    PixeltraceMaskConfig config = const PixeltraceMaskConfig(),
  ]) {
    for (final mask in _masks) {
      final merged = config.merge(mask.configOverride);
      final outline = mask.paintedOutline(
        clipToVisible:
            merged.clipToVisible ?? PixeltraceMaskConfig.kDefaultClipToVisible,
        color: merged.color ?? PixeltraceMaskConfig.kDefaultColor,
      );
      if (outline != null) {
        into.add((outline: outline, override: mask.configOverride));
      }
    }
  }
}

/// A mask's outline in one frame, with the mask's override. The override is
/// kept unmerged because the config under it may change while the outline is
/// still trailing.
typedef CollectedMask = ({MaskOutline outline, PixeltraceMaskConfig? override});

/// Where one mask is and what it is filled with: its outline in its own
/// coordinates, and the affine transform taking those to physical pixels of
/// its view. The six numbers are
/// named and ordered as a canvas 2D transform's are, so (x, y) lands at
/// (a*x + c*y + e, b*x + d*y + f).
///
/// [clip], in the same physical pixels, is where the mask stops being visible.
/// It is null unless it actually cuts into the mask.
@immutable
class MaskOutline {
  final RRect shape;
  final double a, b, c, d, e, f;
  final Color color;
  final Rect? clip;

  const MaskOutline(
    this.shape, {
    this.color = PixeltraceMaskConfig.kDefaultColor,
    this.clip,
    this.a = 1,
    this.b = 0,
    this.c = 0,
    this.d = 1,
    this.e = 0,
    this.f = 0,
  });

  /// A plain rectangle already in physical pixels.
  MaskOutline.rect(
    Rect rect, {
    Color color = PixeltraceMaskConfig.kDefaultColor,
    Rect? clip,
  }) : this(
         RRect.fromRectAndRadius(rect, Radius.zero),
         color: color,
         clip: clip,
       );

  @override
  bool operator ==(Object other) =>
      other is MaskOutline &&
      shape == other.shape &&
      color == other.color &&
      clip == other.clip &&
      a == other.a &&
      b == other.b &&
      c == other.c &&
      d == other.d &&
      e == other.e &&
      f == other.f;

  @override
  int get hashCode => Object.hash(shape, color, clip, a, b, c, d, e, f);

  @override
  String toString() =>
      'MaskOutline($shape, $color, clip $clip, $a, $b, $c, $d, $e, $f)';
}

/// Where the masks have been recently.
///
/// Times are milliseconds on any one clock. A frame's positions stand until
/// the next frame is recorded, so the newest is kept however old it is, and
/// one older than the window still counts while it was current within it.
class MaskHistory {
  final MaskRegistry _registry;

  /// Applies to the masks that have no override.
  PixeltraceMaskConfig config;

  final _frames = Queue<({double atMs, List<CollectedMask> masks})>();

  MaskHistory({
    MaskRegistry? registry,
    this.config = const PixeltraceMaskConfig(),
  }) : _registry = registry ?? MaskRegistry.instance;

  /// Records where the masks are now. Call once per Flutter frame, after
  /// paint.
  void snapshot(double nowMs) {
    _prune(nowMs);
    final masks = <CollectedMask>[];
    _registry.collect(masks, config);
    _frames.add((atMs: nowMs, masks: masks));
  }

  /// Every distinct outline a mask had within its trail before [nowMs].
  Set<MaskOutline> recent(double nowMs) {
    _prune(nowMs);
    final outlines = <MaskOutline>{};
    for (var i = 0; i < _frames.length; i++) {
      final untilMs = _untilMs(i);
      for (final mask in _frames.elementAt(i).masks) {
        if (_trails(mask, untilMs, nowMs)) {
          outlines.add(mask.outline);
        }
      }
    }
    return outlines;
  }

  /// When the frame at [index] stopped being the current one.
  double _untilMs(int index) => index + 1 < _frames.length
      ? _frames.elementAt(index + 1).atMs
      : double.infinity;

  bool _trails(CollectedMask mask, double untilMs, double nowMs) =>
      untilMs >
      nowMs -
          (config.merge(mask.override).trail ??
                      PixeltraceMaskConfig.kDefaultTrail)
                  .inMicroseconds /
              1000;

  void _prune(double nowMs) {
    while (_frames.length > 1 &&
        !_frames.first.masks.any((mask) => _trails(mask, _untilMs(0), nowMs))) {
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
  PixeltraceMaskConfig? configOverride;

  EdgeInsets get inflate => _inflate;
  EdgeInsets _inflate;
  set inflate(EdgeInsets value) {
    assert(value.isNonNegative, 'a mask cannot cover less than its child');
    _inflate = value;
  }

  RenderPixeltraceMask({
    MaskRegistry? registry,
    this.shape = const PixeltraceRectangleMaskShape(),
    EdgeInsets inflate = EdgeInsets.zero,
    this.configOverride,
    RenderBox? child,
  }) : assert(inflate.isNonNegative, 'a mask cannot cover less than its child'),
       _inflate = inflate,
       _registry = registry ?? MaskRegistry.instance,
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
  /// With [clipToVisible], that includes being clipped away entirely.
  MaskOutline? paintedOutline({
    required bool clipToVisible,
    required Color color,
  }) {
    final layer = this.layer;
    final root = owner?.rootNode;
    if (layer == null || !layer.attached || root is! RenderView) {
      return null;
    }
    if (size.isEmpty) {
      return null;
    }
    // The shape is fitted after inflating, so a rectangle keeps square corners
    // and a stadium stays a stadium.
    final box = inflate.inflateRect(Offset.zero & size);

    final path = <RenderObject>[this];
    for (var node = parent; node != null; node = node.parent) {
      path.add(node);
    }
    // One walk down from the root yields both the transform, as
    // getTransformTo(null) would (it too leaves out the root's own), and the
    // intersection of every ancestor's clip. A clip that is not a rectangle,
    // or not upright, counts as its bounding box, which only ever masks more.
    final transform = Matrix4.identity();
    var visible = clipToVisible ? Offset.zero & root.size : null;
    for (var i = path.length - 1; i > 0; i--) {
      final ancestor = path[i];
      final child = path[i - 1];
      if (visible != null) {
        final clip = ancestor.describeApproximatePaintClip(child);
        if (clip != null) {
          visible = visible.intersect(
            MatrixUtils.transformRect(transform, clip),
          );
        }
      }
      if (i < path.length - 1) {
        ancestor.applyPaintTransform(child, transform);
      }
    }

    final ratio = root.configuration.devicePixelRatio;
    Rect physical(Rect logical) => Rect.fromLTRB(
      logical.left * ratio,
      logical.top * ratio,
      logical.right * ratio,
      logical.bottom * ratio,
    );

    final bounds = MatrixUtils.transformRect(transform, box);
    Rect? clip;
    if (visible != null) {
      if (!visible.overlaps(bounds)) {
        return null;
      }
      if (visible.intersect(bounds) != bounds) {
        clip = physical(visible);
      }
    }

    final m = transform.storage;
    // Perspective is not affine, so the shape cannot be carried through it.
    // The bounding box of the projected child covers it instead.
    if (m[3] != 0 || m[7] != 0 || m[15] != 1) {
      return MaskOutline.rect(physical(bounds), color: color, clip: clip);
    }
    return MaskOutline(
      maskShapeOutline(shape, box),
      color: color,
      clip: clip,
      a: m[0] * ratio,
      b: m[1] * ratio,
      c: m[4] * ratio,
      d: m[5] * ratio,
      e: m[12] * ratio,
      f: m[13] * ratio,
    );
  }
}
