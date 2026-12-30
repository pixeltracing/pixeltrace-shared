import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// The outline a `PixeltraceMask` blacks out, fitted to its child's box.
///
/// Anything the child paints outside the outline stays visible in the
/// recording, so pick one that covers everything the child shows.
@immutable
sealed class PixeltraceMaskShape {
  const PixeltraceMaskShape();
}

/// The child's whole box.
final class PixeltraceRectangleMaskShape extends PixeltraceMaskShape {
  const PixeltraceRectangleMaskShape();
}

/// The child's box with its corners rounded by [borderRadius].
final class PixeltraceRoundedMaskShape extends PixeltraceMaskShape {
  final BorderRadius borderRadius;

  const PixeltraceRoundedMaskShape(this.borderRadius);

  @override
  bool operator ==(Object other) =>
      other is PixeltraceRoundedMaskShape && borderRadius == other.borderRadius;

  @override
  int get hashCode => borderRadius.hashCode;
}

/// A pill: the child's box with its two shorter sides made semicircles. A
/// circle if the box is square.
final class PixeltraceStadiumMaskShape extends PixeltraceMaskShape {
  const PixeltraceStadiumMaskShape();
}

/// [shape] fitted to a box of [size] with its top left at the origin. Every
/// shape is some rounded rectangle, which is what lets the compositor draw
/// them all one way.
RRect maskShapeOutline(PixeltraceMaskShape shape, Size size) {
  final rect = Offset.zero & size;
  return switch (shape) {
    PixeltraceRectangleMaskShape() => RRect.fromRectAndRadius(
      rect,
      Radius.zero,
    ),
    PixeltraceRoundedMaskShape(:final borderRadius) =>
      borderRadius.toRRect(rect).scaleRadii(),
    PixeltraceStadiumMaskShape() => RRect.fromRectAndRadius(
      rect,
      Radius.circular(size.shortestSide / 2),
    ),
  };
}
