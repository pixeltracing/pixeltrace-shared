@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:ui' show Color, RRect, Radius, Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:pixeltrace_flutter/src/internal/config.dart';
import 'package:pixeltrace_flutter/src/internal/mask_registry.dart';
import 'package:pixeltrace_flutter/src/internal/web/canvas_compositor.dart';
import 'package:web/web.dart' as web;

import 'frame_probe.dart';

const _kEncodeWidth = 320;
const _kEncodeHeight = 180;

/// A canvas filled with an unmistakable colour, so a frame showing the
/// compositor's black background instead of the source is detectable.
web.HTMLCanvasElement _filledCanvas(int width, int height) {
  final canvas = web.document.createElement('canvas') as web.HTMLCanvasElement
    ..width = width
    ..height = height;
  final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D;
  ctx.fillStyle = '#ff00ff'.toJS;
  ctx.fillRect(0, 0, width, height);
  return canvas;
}

bool _isColor(Rgba p, Color color) {
  final argb = color.toARGB32();
  return (p.$1 - ((argb >> 16) & 0xFF)).abs() <= 2 &&
      (p.$2 - ((argb >> 8) & 0xFF)).abs() <= 2 &&
      (p.$3 - (argb & 0xFF)).abs() <= 2;
}

bool isMasked(Rgba p) => _isColor(p, PixeltraceMaskConfig.kDefaultColor);

/// Whether [p] is the magenta of [_filledCanvas].
bool isContent(Rgba p) => p.$1 > 200 && p.$3 > 200;

void main() {
  late CanvasCompositor compositor;

  setUp(() {
    compositor = CanvasCompositor(width: _kEncodeWidth, height: _kEncodeHeight);
  });
  tearDown(() => compositor.dispose());

  test('a composited frame is not blank', () async {
    compositor.source = _filledCanvas(_kEncodeWidth, _kEncodeHeight);

    final frame = compositor.composite(1000)!;
    addTearDown(() => frame.close());

    expect(frame.displayWidth, _kEncodeWidth);
    expect(frame.displayHeight, _kEncodeHeight);
    expect(frame.timestamp, 1000);

    final rgba = await readRgba(frame);
    expectNotBlank(probeGrid(rgba, _kEncodeWidth, _kEncodeHeight));
  });

  test('a taller source is letterboxed, not stretched', () async {
    // 1:1 into 16:9 -> bars down both sides, content down the middle.
    compositor.source = _filledCanvas(_kEncodeHeight, _kEncodeHeight);

    final frame = compositor.composite(2000)!;
    addTearDown(() => frame.close());
    final rgba = await readRgba(frame);

    final centre = pixelAt(
      rgba,
      _kEncodeWidth,
      _kEncodeWidth ~/ 2,
      _kEncodeHeight ~/ 2,
    );
    expect(centre.$1, greaterThan(0), reason: 'content missing: $centre');

    for (final x in [2, _kEncodeWidth - 3]) {
      final bar = pixelAt(rgba, _kEncodeWidth, x, _kEncodeHeight ~/ 2);
      expect(
        (bar.$1, bar.$2, bar.$3),
        (0, 0, 0),
        reason: 'letterbox bar at x=$x is not black: $bar',
      );
    }
  });

  test(
    'a shrunken source does not leave the previous frame in the margin',
    () async {
      compositor.source = _filledCanvas(_kEncodeWidth, _kEncodeHeight);
      compositor.composite(1000)!.close();

      // Same compositor, narrower source: the margin it now leaves must be
      // repainted rather than still showing the full-bleed frame before it.
      compositor.source = _filledCanvas(_kEncodeHeight, _kEncodeHeight);
      final frame = compositor.composite(2000)!;
      addTearDown(() => frame.close());

      final rgba = await readRgba(frame);
      final bar = pixelAt(rgba, _kEncodeWidth, 2, _kEncodeHeight ~/ 2);
      expect((bar.$1, bar.$2, bar.$3), (0, 0, 0), reason: 'stale margin: $bar');
    },
  );

  test('there is nothing to composite without a source', () {
    expect(compositor.composite(1000), isNull);
  });

  test('there is nothing to composite from a zero-sized source', () {
    compositor.source = _filledCanvas(0, 0);
    expect(compositor.composite(1000), isNull);
  });

  test('a mask is covered and its surroundings are not', () async {
    compositor.source = _filledCanvas(_kEncodeWidth, _kEncodeHeight);

    final frame = compositor.composite(
      1000,
      masks: [MaskOutline.rect(const Rect.fromLTWH(100, 50, 60, 40))],
    )!;
    addTearDown(() => frame.close());
    final rgba = await readRgba(frame);

    Rgba at(int x, int y) => pixelAt(rgba, _kEncodeWidth, x, y);
    for (final (x, y) in [(100, 50), (130, 70), (159, 89)]) {
      final p = at(x, y);
      expect(isMasked(p), isTrue, reason: 'unmasked at $x,$y: $p');
    }
    for (final (x, y) in [(97, 70), (162, 70), (130, 47), (130, 92)]) {
      expect(isContent(at(x, y)), isTrue, reason: 'over-masked at $x,$y');
    }
  });

  test('a mask lands on its content when the source is letterboxed', () async {
    // 1:1 into 16:9 -> content spans x 70..250 at scale 1.
    compositor.source = _filledCanvas(_kEncodeHeight, _kEncodeHeight);

    final frame = compositor.composite(
      1000,
      masks: [MaskOutline.rect(const Rect.fromLTWH(0, 0, 40, 40))],
    )!;
    addTearDown(() => frame.close());
    final rgba = await readRgba(frame);

    final masked = pixelAt(rgba, _kEncodeWidth, 90, 20);
    expect(isMasked(masked), isTrue, reason: '$masked');
    final clear = pixelAt(rgba, _kEncodeWidth, 130, 20);
    expect(isContent(clear), isTrue, reason: '$clear');
  });

  test('a rounded mask leaves its corners showing', () async {
    compositor.source = _filledCanvas(_kEncodeWidth, _kEncodeHeight);

    // A 60 x 40 pill placed at 100,50.
    final frame = compositor.composite(
      1000,
      masks: [
        MaskOutline(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(0, 0, 60, 40),
            const Radius.circular(20),
          ),
          e: 100,
          f: 50,
        ),
      ],
    )!;
    addTearDown(() => frame.close());
    final rgba = await readRgba(frame);

    Rgba at(int x, int y) => pixelAt(rgba, _kEncodeWidth, x, y);
    for (final (x, y) in [
      (130, 70),
      (102, 70),
      (157, 70),
      (130, 51),
      (130, 88),
    ]) {
      expect(isMasked(at(x, y)), isTrue, reason: 'unmasked at $x,$y');
    }
    for (final (x, y) in [(101, 51), (158, 51), (101, 88), (158, 88)]) {
      expect(isContent(at(x, y)), isTrue, reason: 'corner masked at $x,$y');
    }
  });

  test('a scaled mask scales its radii with it', () async {
    compositor.source = _filledCanvas(_kEncodeWidth, _kEncodeHeight);

    // The same pill as above, described at half size and scaled by two.
    final frame = compositor.composite(
      1000,
      masks: [
        MaskOutline(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(0, 0, 30, 20),
            const Radius.circular(10),
          ),
          a: 2,
          d: 2,
          e: 100,
          f: 50,
        ),
      ],
    )!;
    addTearDown(() => frame.close());
    final rgba = await readRgba(frame);

    Rgba at(int x, int y) => pixelAt(rgba, _kEncodeWidth, x, y);
    expect(isMasked(at(102, 70)), isTrue);
    expect(isMasked(at(157, 70)), isTrue);
    expect(isContent(at(101, 51)), isTrue, reason: 'corner masked');
    expect(isContent(at(158, 88)), isTrue, reason: 'corner masked');
  });

  test('a rotated mask covers the rotated box, not its bounding box', () async {
    compositor.source = _filledCanvas(_kEncodeWidth, _kEncodeHeight);

    // An 80 x 20 box turned 45 degrees about its top left corner at 160,40.
    // It runs down and to the right, and its bounding box is 140..220 by
    // 40..110.
    const s = 0.7071067811865476;
    final frame = compositor.composite(
      1000,
      masks: [
        MaskOutline(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(0, 0, 80, 20),
            Radius.zero,
          ),
          a: s,
          b: s,
          c: -s,
          d: s,
          e: 160,
          f: 40,
        ),
      ],
    )!;
    addTearDown(() => frame.close());
    final rgba = await readRgba(frame);

    Rgba at(int x, int y) => pixelAt(rgba, _kEncodeWidth, x, y);
    // Along the box's centre line, local (10..70, 10).
    for (final (x, y) in [(160, 54), (181, 75), (202, 96)]) {
      expect(isMasked(at(x, y)), isTrue, reason: 'unmasked at $x,$y');
    }
    // Inside the bounding box but off the box itself.
    for (final (x, y) in [(215, 45), (145, 105)]) {
      expect(isContent(at(x, y)), isTrue, reason: 'over-masked at $x,$y');
    }
  });

  test(
    'a mask is filled with its own colour, solid whatever its opacity',
    () async {
      compositor.source = _filledCanvas(_kEncodeWidth, _kEncodeHeight);

      const color = Color(0x2000C040);
      final frame = compositor.composite(
        1000,
        masks: [
          MaskOutline.rect(const Rect.fromLTWH(100, 50, 60, 40), color: color),
          MaskOutline.rect(const Rect.fromLTWH(200, 50, 60, 40)),
        ],
      )!;
      addTearDown(() => frame.close());
      final rgba = await readRgba(frame);

      final own = pixelAt(rgba, _kEncodeWidth, 130, 70);
      expect(_isColor(own, const Color(0xFF00C040)), isTrue, reason: '$own');
      final other = pixelAt(rgba, _kEncodeWidth, 230, 70);
      expect(isMasked(other), isTrue, reason: '$other');
    },
  );

  test('a clipped rectangular mask stops at its clip', () async {
    compositor.source = _filledCanvas(_kEncodeWidth, _kEncodeHeight);

    final frame = compositor.composite(
      1000,
      masks: [
        MaskOutline.rect(
          const Rect.fromLTWH(100, 50, 60, 40),
          clip: const Rect.fromLTWH(0, 70, 320, 110),
        ),
      ],
    )!;
    addTearDown(() => frame.close());
    final rgba = await readRgba(frame);

    Rgba at(int x, int y) => pixelAt(rgba, _kEncodeWidth, x, y);
    expect(isMasked(at(130, 72)), isTrue);
    expect(isMasked(at(130, 88)), isTrue);
    expect(isContent(at(130, 67)), isTrue, reason: 'masked outside its clip');
  });

  test('a clipped rounded mask stops at its clip, and the clip is lifted '
      'for the next mask', () async {
    compositor.source = _filledCanvas(_kEncodeWidth, _kEncodeHeight);

    final pill = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0, 0, 60, 40),
      const Radius.circular(20),
    );
    final frame = compositor.composite(
      1000,
      masks: [
        MaskOutline(
          pill,
          clip: const Rect.fromLTWH(0, 70, 320, 110),
          e: 100,
          f: 50,
        ),
        MaskOutline(pill, e: 200, f: 50),
      ],
    )!;
    addTearDown(() => frame.close());
    final rgba = await readRgba(frame);

    Rgba at(int x, int y) => pixelAt(rgba, _kEncodeWidth, x, y);
    expect(isMasked(at(130, 72)), isTrue);
    expect(isContent(at(130, 60)), isTrue, reason: 'masked outside its clip');
    expect(isMasked(at(230, 60)), isTrue, reason: 'clip outlived its mask');
  });
}
