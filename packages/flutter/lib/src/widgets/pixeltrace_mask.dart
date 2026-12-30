import 'package:flutter/widgets.dart';

import '../internal/mask_registry.dart';

/// Blacks out the area of [child] in the recording. The app itself looks and
/// behaves the same.
///
/// The masked area is the child's bounding box, so a rotated or clipped child
/// masks somewhat more than it shows.
class PixeltraceMask extends SingleChildRenderObjectWidget {
  const PixeltraceMask({required Widget super.child, super.key});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderPixeltraceMask();
}
