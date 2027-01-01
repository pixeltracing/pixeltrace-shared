import 'dart:math' as math;

/// Where a source image lands inside the encode surface, in encode pixels.
///
/// Deliberately free of `dart:ui` and `package:web` so the arithmetic — the
/// part that is easy to get wrong and impossible to eyeball in a browser — can
/// be tested on the VM.
class FitRect {
  final double left;
  final double top;
  final double width;
  final double height;

  const FitRect({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  /// Nothing to draw. Produced for a source or destination with no area.
  static const empty = FitRect(left: 0, top: 0, width: 0, height: 0);

  bool get isEmpty => width <= 0 || height <= 0;

  FitRect intersect(FitRect other) {
    final l = math.max(left, other.left);
    final t = math.max(top, other.top);
    final r = math.min(left + width, other.left + other.width);
    final b = math.min(top + height, other.top + other.height);
    return FitRect(left: l, top: t, width: r - l, height: b - t);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FitRect &&
          left == other.left &&
          top == other.top &&
          width == other.width &&
          height == other.height;

  @override
  int get hashCode => Object.hash(left, top, width, height);

  @override
  String toString() => 'FitRect($left, $top, $width x $height)';
}

/// Fits a [srcWidth] x [srcHeight] image inside a [dstWidth] x [dstHeight]
/// surface, preserving aspect ratio and centering what is left over.
///
/// The encode size is fixed for a session while the captured canvas is not, so
/// this is what absorbs a surface swap or a browser resize: the source changes
/// size, the encoder never learns about it.
///
/// Upscaling is allowed. A canvas smaller than the encode surface still fills
/// it rather than sitting in the middle of a black field, which is what a host
/// watching the recording expects to see.
FitRect letterboxFit({
  required num srcWidth,
  required num srcHeight,
  required num dstWidth,
  required num dstHeight,
}) {
  if (srcWidth <= 0 || srcHeight <= 0 || dstWidth <= 0 || dstHeight <= 0) {
    return FitRect.empty;
  }

  final scale = math.min(dstWidth / srcWidth, dstHeight / srcHeight);
  final width = srcWidth * scale;
  final height = srcHeight * scale;
  return FitRect(
    left: (dstWidth - width) / 2,
    top: (dstHeight - height) / 2,
    width: width.toDouble(),
    height: height.toDouble(),
  );
}

/// The whole encode pixels covered by a rectangle given in source pixels, once
/// a [srcWidth] x [srcHeight] source has been drawn at [fit].
///
/// Edges round outward: a mask that stops short by a fraction of a pixel leaves
/// a readable sliver, while one that overshoots costs nothing.
FitRect coverInFit(
  FitRect fit, {
  required num srcWidth,
  required num srcHeight,
  required double left,
  required double top,
  required double right,
  required double bottom,
}) {
  if (fit.isEmpty || srcWidth <= 0 || srcHeight <= 0) {
    return FitRect.empty;
  }
  final scaleX = fit.width / srcWidth;
  final scaleY = fit.height / srcHeight;
  final l = (fit.left + left * scaleX).floorToDouble();
  final t = (fit.top + top * scaleY).floorToDouble();
  final r = (fit.left + right * scaleX).ceilToDouble();
  final b = (fit.top + bottom * scaleY).ceilToDouble();
  return FitRect(left: l, top: t, width: r - l, height: b - t);
}

/// Where a point given in source pixels lands in a [dstWidth] x [dstHeight]
/// frame once a [srcWidth] x [srcHeight] source has been drawn at [fit], each
/// coordinate as a fraction of the frame.
///
/// A point off the source is moved to its nearest edge, and [inside] says
/// whether that happened.
({double x, double y, bool inside}) pointInFit(
  FitRect fit, {
  required num srcWidth,
  required num srcHeight,
  required num dstWidth,
  required num dstHeight,
  required double x,
  required double y,
}) {
  final fx = x / srcWidth;
  final fy = y / srcHeight;
  return (
    x: (fit.left + fx.clamp(0, 1) * fit.width) / dstWidth,
    y: (fit.top + fy.clamp(0, 1) * fit.height) / dstHeight,
    inside: fx >= 0 && fx <= 1 && fy >= 0 && fy <= 1,
  );
}
