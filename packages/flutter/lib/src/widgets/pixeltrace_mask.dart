import 'package:flutter/widgets.dart';

import '../internal/config.dart';
import '../internal/mask_registry.dart';
import '../internal/mask_shape.dart';

/// Covers the area of [child] in the recording with a solid [color]. The app itself looks and
/// behaves the same.
///
/// The masked area is [shape] fitted to the child's box grown by [inflate],
/// and follows the child when it is scaled, rotated or skewed. Under a
/// perspective transform it is the bounding box of that instead, whatever the
/// [shape].
class PixeltraceMask extends SingleChildRenderObjectWidget {
  /// The outline that is covered. Defaults to the child's whole box.
  ///
  /// Nothing checks that the child stays inside it: a child that paints into
  /// the corners a rounded shape leaves out is recorded there.
  final PixeltraceMaskShape shape;

  /// What the outline is filled with in the recording. Defaults to a near
  /// black.
  ///
  /// Its opacity is ignored: the fill is always solid, or the child would
  /// show through.
  final Color color;

  /// How far the masked area reaches beyond the child's box on each side, in
  /// logical pixels. No side may be negative.
  ///
  /// Unlike padding, this takes no space in the app: layout is unchanged and
  /// only the recording covers more. Use it to keep the child clear of the
  /// corners a rounded [shape] cuts off.
  final EdgeInsets inflate;

  /// Whether the masked area stops where something above this widget clips
  /// it, such as the edge of a scrolling list. Null (the default) follows
  /// `PixeltraceMaskConfig.clipToVisible`.
  final bool? clipToVisible;

  const PixeltraceMask({
    required Widget super.child,
    this.shape = const PixeltraceRectangleMaskShape(),
    this.color = kDefaultMaskColor,
    this.inflate = EdgeInsets.zero,
    this.clipToVisible,
    super.key,
  });

  @override
  RenderObject createRenderObject(BuildContext context) => RenderPixeltraceMask(
    shape: shape,
    color: color,
    inflate: inflate,
    clipToVisible: clipToVisible,
  );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderPixeltraceMask renderObject,
  ) {
    renderObject
      ..shape = shape
      ..color = color
      ..inflate = inflate
      ..clipToVisible = clipToVisible;
  }
}
