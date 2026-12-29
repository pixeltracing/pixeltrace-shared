import '../config.dart';
import '../connection.dart';
import '../errors.dart';
import 'webcodecs_connection.dart';

PixeltraceConnection createConnection(
  PixeltraceServiceConfig config,
  PixeltraceErrorSink sink,
) => WebcodecsConnection(config, sink);
