import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';

const kDefaultEndpoint = 'https://ingest.pixeltrace.dev';

/// Dimensions frames are composited and encoded at. Fixed for the whole
/// session, so a surface swap only changes the fit, never the encoder.
const kDefaultEncodeWidth = 1280;
const kDefaultEncodeHeight = 720;

/// Flutter rasterizes asynchronously on the web: one scene renders while at
/// most one more waits, and a newer scene replaces the waiting one. The canvas
/// therefore shows the last scene to finish, which was laid out up to about
/// two raster times ago, and nothing public says which scene that is. Masking
/// every position a mask held in that time covers the gap.
///
/// It is a span of time and not a count of frames because the gap is: a count
/// would cover half as long on a 120 Hz display as on a 60 Hz one. The value
/// is a guess, not a measured bound.
const kDefaultMaskTrail = Duration(milliseconds: 133);

/// A black soft enough not to look like a hole punched in the recording.
const kDefaultMaskColor = Color(0xFF0B1120);

/// Where and how the SDK connects to Pixeltrace.
class PixeltraceServiceConfig {
  /// The project's site key that will receive this traffic.
  final String projectKey;

  /// URL of the ingest service.
  final String endpoint;

  /// Overrides where the capture worker is loaded from. Null serves the copy bundled with the package, which is what
  /// nearly every host wants; set it only when a content security policy
  /// requires the bundle to come from your own origin.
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
  /// How long a mask keeps covering the places it has just been.
  ///
  /// The recording cannot tell exactly which of the last few rendered frames
  /// it is looking at, so a mask that moves (in a scrolling list, say) covers
  /// everywhere it was during this time. Longer is safer and covers more
  /// around moving masks. Shorter covers less, and risks masked content
  /// showing for a frame where the app renders slowly; at zero, expect that
  /// whenever a mask moves. A mask that stays put is covered regardless.
  ///
  /// The default may change between releases.
  final Duration trail;

  /// Whether a mask covers only the part of itself that is on screen.
  ///
  /// When true (the default), a mask is cut off where something above it in
  /// the widget tree clips it: a masked row scrolled halfway out of a list
  /// stops at the edge of the list, and does not cover what is next to it.
  /// When false, every mask covers its whole area regardless.
  ///
  /// This goes by the clips that widgets report, so turn it off if masked
  /// content shows where a custom widget claims to clip and does not.
  /// `PixeltraceMask.clipToVisible` overrides this for one mask.
  final bool clipToVisible;

  const PixeltraceMaskConfig({
    this.trail = kDefaultMaskTrail,
    this.clipToVisible = true,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PixeltraceMaskConfig &&
          trail == other.trail &&
          clipToVisible == other.clipToVisible;

  @override
  int get hashCode => Object.hash(trail, clipToVisible);
}

class PixeltraceCaptureConfig {
  /// Target (and maximum) frames per second to capture. This is best-effort,
  /// and the capture will automatically degrade in the presence of network
  /// congestion, dropping either frames or resolution as required.
  final int fps;

  /// When true (the default), Pixeltrace capture is enabled.
  final bool captureEnabled;

  /// When true, Pixeltrace capture is enabled even in [kDebugMode].
  final bool captureInDebugMode;

  /// Can be changed while recording.
  final PixeltraceMaskConfig maskConfig;

  /// Whether capture is active, accounting for [captureInDebugMode].
  bool get enabled => captureEnabled && (!kDebugMode || captureInDebugMode);

  const PixeltraceCaptureConfig({
    required this.fps,
    this.captureEnabled = true,
    this.captureInDebugMode = false,
    this.maskConfig = const PixeltraceMaskConfig(),
  });
}
