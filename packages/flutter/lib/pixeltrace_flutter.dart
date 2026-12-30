/// Flutter SDK for session recording.
library;

export 'src/pixeltrace.dart' show Pixeltrace;

export 'src/internal/config.dart'
    show PixeltraceServiceConfig, PixeltraceCaptureConfig, PixeltraceMaskConfig;

export 'src/internal/errors.dart'
    show
        PixeltraceErrorSink,
        DefaultErrorSink,
        NullErrorSink,
        PixeltraceServiceException,
        PixeltraceCaptureException;

export 'src/internal/mask_shape.dart'
    show
        PixeltraceMaskShape,
        PixeltraceRectangleMaskShape,
        PixeltraceRoundedMaskShape,
        PixeltraceStadiumMaskShape;

export 'src/widgets/pixeltrace_mask.dart' show PixeltraceMask;
