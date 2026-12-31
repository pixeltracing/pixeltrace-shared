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

  /// How far the masked area reaches beyond the child's box on each side in
  /// logical pixels. This inflation does not change app layout, and only
  /// affects the mask's visual size in the recording.
  final EdgeInsets inflate;

  /// Overrides `PixeltraceCaptureConfig.maskConfig` for this mask, field by
  /// field: a field left null here follows the capture's config.
  final PixeltraceMaskConfig? configOverride;

  const PixeltraceMask({
    required Widget super.child,
    this.shape = const PixeltraceRectangleMaskShape(),
    this.inflate = EdgeInsets.zero,
    this.configOverride,
    super.key,
  });

  @override
  RenderObject createRenderObject(BuildContext context) => RenderPixeltraceMask(
    shape: shape,
    inflate: inflate,
    configOverride: configOverride,
  );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderPixeltraceMask renderObject,
  ) {
    renderObject
      ..shape = shape
      ..inflate = inflate
      ..configOverride = configOverride;
  }
}
