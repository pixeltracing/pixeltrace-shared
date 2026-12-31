import 'package:flutter/widgets.dart';

import 'internal/config.dart';
import 'internal/errors.dart';
import 'widgets/pixeltrace_capture.dart';
import 'widgets/pixeltrace_service.dart';

/// Configurable recording of the Flutter app containing this widget.
///
/// Currently, this captures the entire app, and therefore can technically be
/// inserted anywhere in the widget tree. In future, this API may change to
/// capture only the subtree rooted at [child].
class Pixeltrace extends StatelessWidget {
  /// Configures the connection to the Pixeltrace ingestion service.
  final PixeltraceServiceConfig serviceConfig;

  /// Configures how the session is recorded.
  final PixeltraceCaptureConfig captureConfig;

  /// Configures where and how Pixeltrace errors are surfaced.
  final PixeltraceErrorSink errorSink;

  final Widget? child;

  const Pixeltrace({
    required this.serviceConfig,
    required this.captureConfig,
    this.errorSink = const DefaultErrorSink(),
    this.child,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return PixeltraceService(
      config: serviceConfig,
      errorSink: errorSink,
      child: PixeltraceCapture(config: captureConfig, child: child),
    );
  }
}
