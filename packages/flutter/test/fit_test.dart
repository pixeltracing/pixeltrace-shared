import 'package:flutter_test/flutter_test.dart';
import 'package:pixeltrace_flutter/src/internal/fit.dart';

void main() {
  group('letterboxFit', () {
    test('fills the surface when the aspect ratios match', () {
      final fit = letterboxFit(
        srcWidth: 640,
        srcHeight: 360,
        dstWidth: 1280,
        dstHeight: 720,
      );
      expect(fit, const FitRect(left: 0, top: 0, width: 1280, height: 720));
    });

    test('bars the sides of a source taller than the surface', () {
      // 3:4 into 16:9 -> full height, centered horizontally.
      final fit = letterboxFit(
        srcWidth: 540,
        srcHeight: 720,
        dstWidth: 1280,
        dstHeight: 720,
      );
      expect(fit.height, 720);
      expect(fit.width, 540);
      expect(fit.top, 0);
      expect(fit.left, (1280 - 540) / 2);
    });

    test('bars the top and bottom of a source wider than the surface', () {
      // 2:1 into 16:9 -> full width, centered vertically.
      final fit = letterboxFit(
        srcWidth: 1440,
        srcHeight: 720,
        dstWidth: 1280,
        dstHeight: 720,
      );
      expect(fit.width, 1280);
      expect(fit.height, 640);
      expect(fit.left, 0);
      expect(fit.top, (720 - 640) / 2);
    });

    test('upscales a source smaller than the surface', () {
      final fit = letterboxFit(
        srcWidth: 320,
        srcHeight: 180,
        dstWidth: 1280,
        dstHeight: 720,
      );
      expect(fit, const FitRect(left: 0, top: 0, width: 1280, height: 720));
    });

    test('stays inside the surface for every aspect ratio', () {
      for (final src in const [
        [1, 1],
        [3, 4],
        [16, 9],
        [21, 9],
        [1, 100],
        [100, 1],
        [1919, 1081],
      ]) {
        final fit = letterboxFit(
          srcWidth: src[0],
          srcHeight: src[1],
          dstWidth: 1280,
          dstHeight: 720,
        );
        expect(fit.left, greaterThanOrEqualTo(0), reason: '$src');
        expect(fit.top, greaterThanOrEqualTo(0), reason: '$src');
        expect(
          fit.left + fit.width,
          lessThanOrEqualTo(1280.001),
          reason: '$src',
        );
        expect(
          fit.top + fit.height,
          lessThanOrEqualTo(720.001),
          reason: '$src',
        );

        // Aspect ratio preserved.
        expect(
          fit.width / fit.height,
          closeTo(src[0] / src[1], 1e-9),
          reason: '$src',
        );
      }
    });

    test('a source or surface with no area has nothing to draw', () {
      const sizes = [
        [0, 720, 1280, 720],
        [1280, 0, 1280, 720],
        [1280, 720, 0, 720],
        [1280, 720, 1280, 0],
        [-1280, 720, 1280, 720],
      ];
      for (final s in sizes) {
        final fit = letterboxFit(
          srcWidth: s[0],
          srcHeight: s[1],
          dstWidth: s[2],
          dstHeight: s[3],
        );
        expect(fit.isEmpty, isTrue, reason: '$s');
        expect(fit, FitRect.empty, reason: '$s');
      }
    });
  });

  group('coverInFit', () {
    test('scales a source rectangle and offsets it past the letterbox bar', () {
      // 360x360 into 1280x720 -> scale 2, bars of 280 either side.
      final fit = letterboxFit(
        srcWidth: 360,
        srcHeight: 360,
        dstWidth: 1280,
        dstHeight: 720,
      );
      final cover = coverInFit(
        fit,
        srcWidth: 360,
        srcHeight: 360,
        left: 10,
        top: 20,
        right: 110,
        bottom: 60,
      );
      expect(cover, const FitRect(left: 300, top: 40, width: 200, height: 80));
    });

    test('rounds every edge outward', () {
      // 1920x1080 into 1280x720 -> scale 2/3.
      final fit = letterboxFit(
        srcWidth: 1920,
        srcHeight: 1080,
        dstWidth: 1280,
        dstHeight: 720,
      );
      final cover = coverInFit(
        fit,
        srcWidth: 1920,
        srcHeight: 1080,
        left: 10,
        top: 10,
        right: 20,
        bottom: 20,
      );
      // 6.67..13.33 on both axes.
      expect(cover, const FitRect(left: 6, top: 6, width: 8, height: 8));
    });

    test('covers nothing when there is no fit', () {
      final cover = coverInFit(
        FitRect.empty,
        srcWidth: 100,
        srcHeight: 100,
        left: 0,
        top: 0,
        right: 10,
        bottom: 10,
      );
      expect(cover, FitRect.empty);
    });
  });

  group('pointInFit', () {
    // A 4:3 source in a 16:9 frame: bars of 160 on the left and right.
    final fit = letterboxFit(
      srcWidth: 800,
      srcHeight: 600,
      dstWidth: 1280,
      dstHeight: 720,
    );
    ({double x, double y, bool inside}) at(double x, double y) => pointInFit(
      fit,
      srcWidth: 800,
      srcHeight: 600,
      dstWidth: 1280,
      dstHeight: 720,
      x: x,
      y: y,
    );

    test('places a source point between the letterbox bars', () {
      expect(at(0, 0), (x: 0.125, y: 0, inside: true));
      expect(at(400, 300), (x: 0.5, y: 0.5, inside: true));
      expect(at(800, 600), (x: 0.875, y: 1, inside: true));
    });

    test('moves a point off the source to its nearest edge', () {
      expect(at(-50, 300), (x: 0.125, y: 0.5, inside: false));
      expect(at(400, 700), (x: 0.5, y: 1, inside: false));
    });
  });
}
