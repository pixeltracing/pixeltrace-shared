import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixeltrace_flutter/pixeltrace_flutter.dart';
import 'package:pixeltrace_flutter/src/internal/config.dart';
import 'package:pixeltrace_flutter/src/internal/mask_registry.dart';

List<MaskOutline> _collect() {
  final outlines = <MaskOutline>[];
  MaskRegistry.instance.collect(outlines);
  return outlines;
}

const _kBox = Rect.fromLTWH(0, 0, 100, 40);

/// The outline of an unrotated 100 x 40 rectangular mask whose top left is at
/// [left], [top] in physical pixels.
MaskOutline _boxAt(double left, double top, {double ratio = 1}) => MaskOutline(
  RRect.fromRectAndRadius(_kBox, Radius.zero),
  a: ratio,
  d: ratio,
  e: left,
  f: top,
);

Widget _at(
  double left,
  double top, {
  Widget Function(Widget)? wrap,
  PixeltraceMaskShape shape = const PixeltraceRectangleMaskShape(),
}) {
  final mask = PixeltraceMask(
    shape: shape,
    child: const SizedBox(width: 100, height: 40),
  );
  return Directionality(
    textDirection: TextDirection.ltr,
    child: Stack(
      children: [
        Positioned(left: left, top: top, child: (wrap ?? (w) => w)(mask)),
      ],
    ),
  );
}

void main() {
  testWidgets('a mask reports its place in physical pixels', (tester) async {
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_at(10, 20));

    expect(_collect(), [_boxAt(20, 40, ratio: 2)]);
  });

  testWidgets('a mask follows a transform applied above it', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _at(
        10,
        20,
        wrap: (mask) =>
            Transform.translate(offset: const Offset(5, 7), child: mask),
      ),
    );

    expect(_collect(), [_boxAt(15, 27)]);
  });

  testWidgets('a rounded mask reports its radii', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _at(
        10,
        20,
        shape: const PixeltraceRoundedMaskShape(
          BorderRadius.all(Radius.circular(8)),
        ),
      ),
    );

    expect(
      _collect().single.shape,
      RRect.fromRectAndRadius(_kBox, const Radius.circular(8)),
    );
  });

  testWidgets('radii too large for the box are scaled down to fit', (
    tester,
  ) async {
    await tester.pumpWidget(
      _at(
        10,
        20,
        shape: const PixeltraceRoundedMaskShape(
          BorderRadius.all(Radius.circular(999)),
        ),
      ),
    );

    expect(
      _collect().single.shape,
      RRect.fromRectAndRadius(_kBox, const Radius.circular(20)),
    );
  });

  testWidgets('a stadium rounds by half the shorter side', (tester) async {
    await tester.pumpWidget(
      _at(10, 20, shape: const PixeltraceStadiumMaskShape()),
    );

    expect(
      _collect().single.shape,
      RRect.fromRectAndRadius(_kBox, const Radius.circular(20)),
    );
  });

  testWidgets('a mask reports its colour, and a changed one', (tester) async {
    Widget build(Color? color) => Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: color == null
            ? const PixeltraceMask(child: SizedBox(width: 100, height: 40))
            : PixeltraceMask(
                color: color,
                child: const SizedBox(width: 100, height: 40),
              ),
      ),
    );

    await tester.pumpWidget(build(null));
    expect(_collect().single.color, kDefaultMaskColor);

    await tester.pumpWidget(build(const Color(0xFF204060)));
    expect(_collect().single.color, const Color(0xFF204060));
  });

  testWidgets('a mask picks up a changed shape', (tester) async {
    await tester.pumpWidget(_at(10, 20));
    await tester.pumpWidget(
      _at(10, 20, shape: const PixeltraceStadiumMaskShape()),
    );

    expect(_collect().single.shape.tlRadius, const Radius.circular(20));
  });

  testWidgets('a rotated mask reports the rotation, not a bounding box', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _at(
        10,
        20,
        wrap: (mask) => Transform.rotate(
          angle: math.pi / 2,
          alignment: Alignment.topLeft,
          child: mask,
        ),
      ),
    );

    final outline = _collect().single;
    expect(outline.shape.outerRect, _kBox);
    expect(outline.a, moreOrLessEquals(0));
    expect(outline.b, moreOrLessEquals(1));
    expect(outline.c, moreOrLessEquals(-1));
    expect(outline.d, moreOrLessEquals(0));
    expect(outline.e, moreOrLessEquals(10));
    expect(outline.f, moreOrLessEquals(20));
  });

  testWidgets('a mask under perspective reports its bounding box as a '
      'rectangle', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final transform = Matrix4.identity()
      ..setEntry(3, 2, 0.001)
      ..rotateY(0.5);
    await tester.pumpWidget(
      _at(
        10,
        20,
        shape: const PixeltraceStadiumMaskShape(),
        wrap: (mask) => Transform(transform: transform, child: mask),
      ),
    );

    final outline = _collect().single;
    expect(outline.shape.isRect, isTrue);
    expect((outline.a, outline.b, outline.c, outline.d), (1, 0, 0, 1));
    expect(outline.shape.left, moreOrLessEquals(10));
    expect(outline.shape.top, lessThanOrEqualTo(20));
    expect(outline.shape.bottom, greaterThanOrEqualTo(60));
  });

  testWidgets('a mask that is removed stops reporting', (tester) async {
    await tester.pumpWidget(_at(10, 20));
    await tester.pumpWidget(const SizedBox());

    expect(_collect(), isEmpty);
  });

  testWidgets('an offstage mask reports nothing', (tester) async {
    await tester.pumpWidget(_at(10, 20, wrap: (mask) => Offstage(child: mask)));
    expect(_collect(), isEmpty);
  });

  testWidgets('a mask that goes offstage after being shown reports nothing', (
    tester,
  ) async {
    Widget build(bool offstage) => _at(
      10,
      20,
      wrap: (mask) => Offstage(offstage: offstage, child: mask),
    );

    await tester.pumpWidget(build(false));
    expect(_collect(), hasLength(1));

    await tester.pumpWidget(build(true));
    expect(_collect(), isEmpty);
  });

  testWidgets('a fully transparent mask reports nothing', (tester) async {
    await tester.pumpWidget(
      _at(10, 20, wrap: (mask) => Opacity(opacity: 0, child: mask)),
    );
    expect(_collect(), isEmpty);
  });

  testWidgets('a mask on a route covered by an opaque route reports nothing', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: const Center(
          child: PixeltraceMask(child: SizedBox(width: 100, height: 40)),
        ),
      ),
    );
    expect(_collect(), hasLength(1));

    navigator.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const SizedBox.expand()),
    );
    await tester.pumpAndSettle();
    expect(_collect(), isEmpty);

    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(_collect(), hasLength(1));
  });

  testWidgets('a mask inside a repaint boundary that stops being painted '
      'reports nothing', (tester) async {
    Widget build(bool offstage) => _at(
      10,
      20,
      wrap: (mask) => Offstage(
        offstage: offstage,
        child: RepaintBoundary(child: mask),
      ),
    );

    await tester.pumpWidget(build(false));
    expect(_collect(), hasLength(1));

    await tester.pumpWidget(build(true));
    expect(_collect(), isEmpty);
  });

  group('history', () {
    final before = _boxAt(10, 20);
    final after = _boxAt(300, 20);

    Future<MaskHistory> moved(
      WidgetTester tester, {
      required double atMs,
    }) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final history = MaskHistory(window: const Duration(milliseconds: 100));
      await tester.pumpWidget(_at(10, 20));
      history.snapshot(0);
      await tester.pumpWidget(_at(300, 20));
      history.snapshot(atMs);
      return history;
    }

    testWidgets('keeps where a mask was until the window has passed since '
        'it moved', (tester) async {
      final history = await moved(tester, atMs: 1000);

      expect(history.recent(1000), {before, after});
      expect(history.recent(1099), {before, after});
      expect(history.recent(1100), {after});
    });

    testWidgets('keeps the same span however many frames fall in it', (
      tester,
    ) async {
      final history = await moved(tester, atMs: 1000);

      for (var ms = 1001.0; ms < 1100; ms++) {
        history.snapshot(ms);
      }
      expect(history.recent(1099), {before, after});

      history.snapshot(1100);
      expect(history.recent(1100), {after});
    });

    testWidgets('follows a window changed after the fact', (tester) async {
      final history = await moved(tester, atMs: 1000);

      history.window = const Duration(milliseconds: 40);
      expect(history.recent(1039), {before, after});
      expect(history.recent(1040), {after});
    });

    testWidgets('a zero window keeps only the newest position', (tester) async {
      final history = await moved(tester, atMs: 1000);

      history.window = Duration.zero;
      expect(history.recent(1000), {after});
    });

    testWidgets('keeps the newest position however old it is', (tester) async {
      final history = await moved(tester, atMs: 1000);

      expect(history.recent(60000), {after});
    });
  });
}
