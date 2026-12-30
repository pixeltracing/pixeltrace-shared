import 'package:flutter/rendering.dart';

/// How many Flutter frames of mask positions are filled into each captured
/// frame.
///
/// Flutter rasterizes asynchronously on the web and can drop scenes, so the
/// canvas may be showing any recent frame, not the one just laid out, and
/// nothing public says which. Filling every recent position covers the gap in
/// both directions. The number is a guess, not a measured bound: widening it
/// costs the host app nothing and only over-masks while a mask is moving.
const kMaskHistoryFrames = 8;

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

/// Where the masks were over the last [kMaskHistoryFrames] Flutter frames.
class MaskHistory {
  final MaskRegistry _registry;

  final _frames = List.generate(kMaskHistoryFrames, (_) => <Rect>[]);
  int _next = 0;

  MaskHistory({MaskRegistry? registry})
    : _registry = registry ?? MaskRegistry.instance;

  /// Records where the masks are now, displacing the oldest record. Call once
  /// per Flutter frame, after paint.
  void snapshot() {
    final frame = _frames[_next]..clear();
    _next = (_next + 1) % _frames.length;
    _registry.collect(frame);
  }

  /// Every distinct rectangle a mask occupied in the recorded frames.
  Set<Rect> recent() => {for (final frame in _frames) ...frame};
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
