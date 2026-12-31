import 'package:flutter/widgets.dart';

import '../internal/config.dart';
import '../internal/mask_registry.dart';
import '../internal/mask_shape.dart';

/// Covers the area of [child] (in the Pixeltrace recording) with an obscuring
/// mask.
///
/// Pixeltrace performs mask compositing before video frames ever leave the
/// client device. Masking is therefore suitable for redaction of sensitive or
/// identifying information (such as PII). As a general principle, masking is
/// conservative and would rather cover too much than too little.
///
/// The masked area is [shape] fitted to the child's transformed box, grown by
/// [inflate] (except for perspective transforms, in which case it is the
/// axis-aligned bounding box instead).
class PixeltraceMask extends SingleChildRenderObjectWidget {
  /// The shape of the mask.
  final PixeltraceMaskShape shape;

  /// The fill color of the mask (alpha is ignored and treated as 0xff).
  final Color color;

  /// How far the masked area reaches beyond the child's box on each side in
  /// logical pixels. This inflation does not change app layout, and only
  /// affects the mask's visual size in the recording.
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
