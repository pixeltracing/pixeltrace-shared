import 'package:flutter/widgets.dart';

import '../internal/mask_registry.dart';
import '../internal/mask_shape.dart';

/// Blacks out the area of [child] in the recording. The app itself looks and
/// behaves the same.
///
/// The masked area is [shape] fitted to the child's box, and follows the
/// child when it is scaled, rotated or skewed. Under a perspective transform
/// it is the bounding box of the child instead, whatever the [shape].
class PixeltraceMask extends SingleChildRenderObjectWidget {
  /// The outline that is blacked out. Defaults to the child's whole box.
  ///
  /// Nothing checks that the child stays inside it: a child that paints into
  /// the corners a rounded shape leaves out is recorded there.
  final PixeltraceMaskShape shape;

  const PixeltraceMask({
    required Widget super.child,
    this.shape = const PixeltraceRectangleMaskShape(),
    super.key,
  });

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderPixeltraceMask(shape: shape);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderPixeltraceMask renderObject,
  ) {
    renderObject.shape = shape;
  }
}
