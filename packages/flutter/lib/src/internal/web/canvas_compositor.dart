import 'dart:js_interop';
import 'dart:ui' show RRect;

import 'package:web/web.dart' as web;

import '../errors.dart';
import '../fit.dart';
import '../mask_registry.dart';

/// Draws whatever canvas it is pointed at onto a fixed-size surface, and hands
/// back the result as a [web.VideoFrame] for the encoder.
///
/// The encode size never changes for the life of a session. A surface swap or
/// a browser resize only changes the fit ([letterboxFit]), which is what makes
/// swaps free on this path.
///
/// Everything here stays on the GPU: the 2D context is deliberately created
/// *without* `willReadFrequently`, and no pixel is ever read back. `drawImage`
/// is then a GPU-to-GPU copy, measured at a p95 of 0.02-0.10 ms on Chromium.
class CanvasCompositor {
  /// Encode surface dimensions, in pixels.
  final int width;
  final int height;

  /// The canvas being composited. Reassignable: a surface swap is a field
  /// write, and cannot fail the session.
  web.HTMLCanvasElement? source;

  final web.OffscreenCanvas _canvas;
  final web.OffscreenCanvasRenderingContext2D _ctx;

  bool _disposed = false;

  /// Builds a compositor over a fresh [width] x [height] encode surface.
  factory CanvasCompositor({required int width, required int height}) {
    final canvas = web.OffscreenCanvas(width, height);
    // No `willReadFrequently`: this surface is written and encoded, never read
    // back, and asking for a readable one moves the whole thing off the GPU.
    final ctx = canvas.getContext('2d');
    if (ctx == null) {
      throw PixeltraceCaptureException(
        message: 'no 2d context on the encode surface',
      );
    }
    return CanvasCompositor._(
      width,
      height,
      canvas,
      ctx as web.OffscreenCanvasRenderingContext2D,
    );
  }

  CanvasCompositor._(this.width, this.height, this._canvas, this._ctx);

  /// Composites the current [source] and returns the frame, or null if there is
  /// nothing to draw.
  ///
  /// [timestampMicros] is the frame's presentation timestamp, in microseconds.
  /// [masks] are covered in the frame.
  ///
  /// The caller owns the returned frame and must transfer or close it.
  web.VideoFrame? composite(
    int timestampMicros, {
    Iterable<MaskOutline> masks = const [],
  }) {
    assert(!_disposed, 'composite after dispose');
    final canvas = source;
    if (canvas == null) {
      return null;
    }

    final fit = letterboxFit(
      srcWidth: canvas.width,
      srcHeight: canvas.height,
      dstWidth: width,
      dstHeight: height,
    );
    if (fit.isEmpty) {
      return null;
    }

    // Repaint the letterbox bars every frame. The source can shrink between
    // composites, and leaving the previous frame's pixels showing through the
    // margin would be both wrong and a way around the masks.
    _ctx.fillStyle = 'black'.toJS;
    _ctx.fillRect(0, 0, width, height);
    _ctx.drawImage(canvas, fit.left, fit.top, fit.width, fit.height);

    for (final mask in masks) {
      _fillMask(mask, fit, canvas.width, canvas.height);
    }

    return web.VideoFrame(
      _canvas,
      web.VideoFrameInit(timestamp: timestampMicros, alpha: 'discard'),
    );
  }

  // Each mask is filled on its own. Collected into one path, a mirrored mask
  // winds the other way and would cancel wherever it overlapped another.
  void _fillMask(MaskOutline mask, FitRect fit, int srcWidth, int srcHeight) {
    final scaleX = fit.width / srcWidth;
    final scaleY = fit.height / srcHeight;
    final shape = mask.shape;
    // Colour only, no alpha: a see-through fill would not be a mask.
    final rgb = mask.color.toARGB32() & 0xFFFFFF;
    _ctx.fillStyle = '#${rgb.toRadixString(16).padLeft(6, '0')}'.toJS;

    // Rounded outward like the mask itself: the pixel a clip edge falls in
    // holds some of what the mask is there to cover.
    FitRect? clip;
    if (mask.clip case final rect?) {
      clip = coverInFit(
        fit,
        srcWidth: srcWidth,
        srcHeight: srcHeight,
        left: rect.left,
        top: rect.top,
        right: rect.right,
        bottom: rect.bottom,
      );
      if (clip.isEmpty) {
        return;
      }
    }

    final upright = mask.b == 0 && mask.c == 0 && mask.a > 0 && mask.d > 0;
    final cover = upright
        ? coverInFit(
            fit,
            srcWidth: srcWidth,
            srcHeight: srcHeight,
            left: mask.a * shape.left + mask.e,
            top: mask.d * shape.top + mask.f,
            right: mask.a * shape.right + mask.e,
            bottom: mask.d * shape.bottom + mask.f,
          )
        : null;

    if (cover != null && shape.isRect) {
      final rect = clip == null ? cover : cover.intersect(clip);
      if (!rect.isEmpty) {
        _ctx.fillRect(rect.left, rect.top, rect.width, rect.height);
      }
      return;
    }

    // A 2D context has no way to lift a clip but to restore the state from
    // before it.
    if (clip != null) {
      _ctx.save();
      _ctx.beginPath();
      _ctx.rect(clip.left, clip.top, clip.width, clip.height);
      _ctx.clip();
    }
    _ctx.beginPath();
    if (cover != null) {
      _ctx.roundRect(
        cover.left,
        cover.top,
        cover.width,
        cover.height,
        _radii(shape, mask.a * scaleX, mask.d * scaleY),
      );
    } else {
      // Rotated, skewed or mirrored: its edges fall where they fall, with no
      // rounding out to whole pixels.
      _ctx.setTransform(
        (mask.a * scaleX).toJS,
        mask.b * scaleY,
        mask.c * scaleX,
        mask.d * scaleY,
        mask.e * scaleX + fit.left,
        mask.f * scaleY + fit.top,
      );
      _ctx.roundRect(
        shape.left,
        shape.top,
        shape.width,
        shape.height,
        _radii(shape, 1, 1),
      );
      _ctx.resetTransform();
    }
    _ctx.fill();
    if (clip != null) {
      _ctx.restore();
    }
  }

  static JSAny _radii(RRect shape, double scaleX, double scaleY) => [
    for (final r in [
      shape.tlRadius,
      shape.trRadius,
      shape.brRadius,
      shape.blRadius,
    ])
      web.DOMPointInit(x: r.x * scaleX, y: r.y * scaleY),
  ].toJS;

  void dispose() {
    if (_disposed) {
      assert(false, 'duplicate dispose');
      return;
    }
    _disposed = true;
    source = null;
  }
}
