import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';

/// Default endpoint of the hosted Pixeltrace ingestion service.
const kDefaultEndpoint = 'https://ingest.pixeltrace.dev';

/// Dimensions frames are composited and encoded at. Fixed for the whole
/// session, meaning that a surface swap only changes the fit (i.e. with
/// letterboxing) of the new surface within this size.
const kDefaultEncodeWidth = 1280;
const kDefaultEncodeHeight = 720;

/// Where and how the SDK connects to Pixeltrace. Changing these options during
/// a recording session will end the session and start a new one.
class PixeltraceServiceConfig {
  /// The project's site key that will receive this traffic.
  final String projectKey;

  /// URL of the ingest service.
  final String endpoint;

  /// Overrides where the capture worker is loaded from. The default of null
  /// serves the copy bundled with the package, which works in most cases.
  /// Provide a value for this when a content security policy requires the
  /// bundle to come from your own origin.
  final String? workerUrl;

  const PixeltraceServiceConfig({
    required this.projectKey,
    this.endpoint = kDefaultEndpoint,
    this.workerUrl,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PixeltraceServiceConfig &&
          projectKey == other.projectKey &&
          endpoint == other.endpoint &&
          workerUrl == other.workerUrl;

  @override
  int get hashCode => Object.hash(projectKey, endpoint, workerUrl);
}

/// How `PixeltraceMask` areas are covered in the recording.
class PixeltraceMaskConfig {
  static const kDefaultTrail = Duration(milliseconds: 66);
  static const kDefaultClipToVisible = true;
  static const kDefaultColor = Color(0xFF0B1120);

  /// How long a mask keeps covering the places it has been.
  ///
  /// Flutter appears to rasterize asynchronously in such a way that the canvas
  /// shows the last scene to finish, which was laid out up to several frames
  /// ago. There is currently no public Flutter API that tells us exactly which
  /// scene that is. So, Pixeltrace draws a mask shape interpolated across the
  /// span of time that the child could plausibly have been visible.
  ///
  /// At 60hz, the default mask trail corresponds to about 4 frames, which is a
  /// reasonable default but may not be enough for e.g. fast-moving scrolled
  /// regions.
  final Duration? trail;

  /// When true (the default), a mask is cut off where something above it in the
  /// widget tree clips it: e.g. a masked row scrolled halfway out of a list
  /// stops at the edge of the list. When false, every mask covers its whole
  /// area regardless of what's on top of it.
  final bool? clipToVisible;

  /// The fill color of the mask (alpha is ignored and treated as 0xff).
  final Color? color;

  const PixeltraceMaskConfig({this.trail, this.clipToVisible, this.color});

  /// Returns this config merged with non-null values from [other].
  PixeltraceMaskConfig merge(PixeltraceMaskConfig? other) => other == null
      ? this
      : PixeltraceMaskConfig(
          trail: other.trail ?? trail,
          clipToVisible: other.clipToVisible ?? clipToVisible,
          color: other.color ?? color,
        );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PixeltraceMaskConfig &&
          trail == other.trail &&
          clipToVisible == other.clipToVisible &&
          color == other.color;

  @override
  int get hashCode => Object.hash(trail, clipToVisible, color);
}

/// Configuration options for the Pixeltrace capture. In general these options
/// can be changed while recording without interrupting the session.
class PixeltraceCaptureConfig {
  /// Max (and best-effort target) frames per second to capture.
  final int fps;

  /// When true (the default), Pixeltrace capture is enabled.
  final bool captureEnabled;

  /// When true, Pixeltrace capture is enabled even in [kDebugMode].
  final bool captureInDebugMode;

  /// Default configuration of masking.
  final PixeltraceMaskConfig maskConfig;

  /// Whether capture is active.
  bool get enabled => captureEnabled && (!kDebugMode || captureInDebugMode);

  const PixeltraceCaptureConfig({
    required this.fps,
    this.captureEnabled = true,
    this.captureInDebugMode = false,
    this.maskConfig = const PixeltraceMaskConfig(),
  });
}
