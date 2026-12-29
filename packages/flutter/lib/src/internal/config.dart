import 'package:flutter/foundation.dart';

const kDefaultEndpoint = 'https://ingest.pixeltrace.dev';

/// Dimensions frames are composited and encoded at. Fixed for the whole
/// session, so a surface swap only changes the fit, never the encoder.
const kDefaultEncodeWidth = 1280;
const kDefaultEncodeHeight = 720;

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

class PixeltraceCaptureConfig {
  /// Target (and maximum) frames per second to capture. This is best-effort,
  /// and the capture will automatically degrade in the presence of network
  /// congestion, dropping either frames or resolution as required.
  final int fps;

  /// When true (the default), Pixeltrace capture is enabled.
  final bool captureEnabled;

  /// When true, Pixeltrace capture is enabled even in [kDebugMode].
  final bool captureInDebugMode;

  /// Whether capture is active, accounting for [captureInDebugMode].
  bool get enabled => captureEnabled && (!kDebugMode || captureInDebugMode);

  const PixeltraceCaptureConfig({
    required this.fps,
    this.captureEnabled = true,
    this.captureInDebugMode = false,
  });
}
