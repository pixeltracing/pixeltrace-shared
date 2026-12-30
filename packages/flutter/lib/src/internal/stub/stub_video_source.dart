import 'dart:ui';

import '../../video_source.dart';
import '../config.dart';

class StubVideoSource extends PixeltraceVideoSource {
  final int fps;
  final PixeltraceMaskConfig maskConfig;
  StubVideoSource({
    required this.fps,
    this.maskConfig = const PixeltraceMaskConfig(),
  });
}

Future<PixeltraceVideoSource> captureFlutterView(
  FlutterView view, {
  required int fps,
  required PixeltraceMaskConfig maskConfig,
}) async {
  return StubVideoSource(fps: fps, maskConfig: maskConfig);
}
