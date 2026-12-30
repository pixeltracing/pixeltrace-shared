import 'package:flutter/widgets.dart';

import '../internal/config.dart';
import '../internal/mask_registry.dart';
import '../internal/mask_shape.dart';

/// Covers the area of [child] in the recording with a solid [color]. The app itself looks and
/// behaves the same.
///
/// The masked area is [shape] fitted to the child's box, and follows the
/// child when it is scaled, rotated or skewed. Under a perspective transform
/// it is the bounding box of the child instead, whatever the [shape].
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

  const PixeltraceMask({
    required Widget super.child,
    this.shape = const PixeltraceRectangleMaskShape(),
    this.color = kDefaultMaskColor,
    super.key,
  });

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderPixeltraceMask(shape: shape, color: color);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderPixeltraceMask renderObject,
  ) {
    renderObject
      ..shape = shape
      ..color = color;
  }
}
