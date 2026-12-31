import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixeltrace_flutter/pixeltrace_flutter.dart';
import 'package:pixeltrace_flutter/src/internal/mask_registry.dart';

List<MaskOutline> _collect() {
  final masks = <CollectedMask>[];
  MaskRegistry.instance.collect(masks);
  return [for (final mask in masks) mask.outline];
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
  EdgeInsets inflate = EdgeInsets.zero,
  PixeltraceMaskConfig? override,
}) {
  final mask = PixeltraceMask(
    shape: shape,
    inflate: inflate,
    configOverride: override,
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

  testWidgets(
    'a mask reports the colour of its override, or else of the config',
    (tester) async {
      Widget build(Color? color) => Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: PixeltraceMask(
            configOverride: color == null
                ? null
                : PixeltraceMaskConfig(color: color),
            child: const SizedBox(width: 100, height: 40),
          ),
        ),
      );

      await tester.pumpWidget(build(null));
      expect(_collect().single.color, PixeltraceMaskConfig.kDefaultColor);

      await tester.pumpWidget(build(const Color(0xFF204060)));
      expect(_collect().single.color, const Color(0xFF204060));

      await tester.pumpWidget(build(null));
      final masks = <CollectedMask>[];
      MaskRegistry.instance.collect(
        masks,
        const PixeltraceMaskConfig(color: Color(0xFF102030)),
      );
      expect(masks.single.outline.color, const Color(0xFF102030));
    },
  );

  testWidgets('an inflated mask reaches past its child by each side\'s '
      'amount, where the child stays put', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _at(10, 20, inflate: const EdgeInsets.fromLTRB(1, 2, 3, 4)),
    );

    final outline = _collect().single;
    expect(outline.shape.outerRect, const Rect.fromLTRB(-1, -2, 103, 44));
    expect(outline.shape.isRect, isTrue);
    expect((outline.e, outline.f), (10, 20));
  });

  testWidgets('a shape is fitted to the inflated box', (tester) async {
    await tester.pumpWidget(
      _at(
        10,
        20,
        shape: const PixeltraceStadiumMaskShape(),
        inflate: const EdgeInsets.all(5),
      ),
    );

    expect(_collect().single.shape.tlRadius, const Radius.circular(25));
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

  group('clipping to what is visible', () {
    // A 100 x 40 mask whose top left is at [left], [top], inside a 200 x 100
    // clip at the origin.
    Widget clipped(double left, double top, {PixeltraceMaskConfig? override}) =>
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: ClipRect(
              child: SizedBox(
                width: 200,
                height: 100,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: left,
                      top: top,
                      child: PixeltraceMask(
                        configOverride: override,
                        child: const SizedBox(width: 100, height: 40),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

    List<MaskOutline> collect({bool clipToVisible = true}) {
      final masks = <CollectedMask>[];
      MaskRegistry.instance.collect(
        masks,
        PixeltraceMaskConfig(clipToVisible: clipToVisible),
      );
      return [for (final mask in masks) mask.outline];
    }

    setUp(() {
      final view =
          TestWidgetsFlutterBinding.instance.platformDispatcher.views.single;
      view.devicePixelRatio = 2;
      addTearDown(view.reset);
    });

    testWidgets('a mask wholly inside a clip reports none', (tester) async {
      await tester.pumpWidget(clipped(10, 20));

      expect(collect(), [_boxAt(20, 40, ratio: 2)]);
    });

    testWidgets('a mask cut by a clip reports it in physical pixels', (
      tester,
    ) async {
      await tester.pumpWidget(clipped(150, 80));

      final outline = collect().single;
      expect(outline.clip, const Rect.fromLTWH(0, 0, 400, 200));
      expect((outline.e, outline.f), (300, 160));
    });

    testWidgets('a mask clipped away entirely reports nothing', (tester) async {
      await tester.pumpWidget(clipped(250, 20));

      expect(collect(), isEmpty);
    });

    testWidgets('a mask off the edge of the view is cut by the view', (
      tester,
    ) async {
      final view = tester.view.physicalSize;
      await tester.pumpWidget(_at(view.width / 2 - 50, 20));

      expect(collect().single.clip, Offset.zero & view);
    });

    testWidgets('an inflated mask is cut where its inflation is', (
      tester,
    ) async {
      await tester.pumpWidget(_at(0, 20, inflate: const EdgeInsets.all(5)));

      expect(collect().single.clip, isNotNull);
    });

    testWidgets('with clipping off, a mask reports no clip and is never '
        'clipped away', (tester) async {
      await tester.pumpWidget(clipped(150, 80));
      expect(collect(clipToVisible: false).single.clip, isNull);

      await tester.pumpWidget(clipped(250, 20));
      expect(collect(clipToVisible: false).single.clip, isNull);
    });

    testWidgets(
      'a mask with an override clips by it, or by the config if it sets none',
      (tester) async {
        await tester.pumpWidget(
          clipped(
            150,
            80,
            override: const PixeltraceMaskConfig(clipToVisible: false),
          ),
        );
        expect(collect().single.clip, isNull);

        await tester.pumpWidget(
          clipped(
            150,
            80,
            override: const PixeltraceMaskConfig(clipToVisible: true),
          ),
        );
        expect(collect(clipToVisible: false).single.clip, isNotNull);

        await tester.pumpWidget(
          clipped(
            150,
            80,
            override: const PixeltraceMaskConfig(trail: Duration.zero),
          ),
        );
        expect(collect(clipToVisible: false).single.clip, isNull);
      },
    );

    testWidgets('a row scrolled partly out of a list is cut by the list', (
      tester,
    ) async {
      final controller = ScrollController(initialScrollOffset: 20);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 200,
              height: 100,
              child: ListView(
                controller: controller,
                children: const [
                  PixeltraceMask(child: SizedBox(height: 40)),
                  SizedBox(height: 400),
                ],
              ),
            ),
          ),
        ),
      );

      final outline = collect().single;
      expect(outline.f, -40);
      expect(outline.clip, const Rect.fromLTWH(0, 0, 400, 200));
    });

    testWidgets('history clips by its config', (tester) async {
      await tester.pumpWidget(clipped(150, 80));
      final history = MaskHistory()..snapshot(0);
      expect(history.recent(0).single.clip, isNotNull);

      history
        ..config = const PixeltraceMaskConfig(clipToVisible: false)
        ..snapshot(1);
      expect(history.recent(1).map((o) => o.clip), contains(null));
    });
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

    PixeltraceMaskConfig trail(int ms) =>
        PixeltraceMaskConfig(trail: Duration(milliseconds: ms));

    Future<MaskHistory> moved(
      WidgetTester tester, {
      required double atMs,
      PixeltraceMaskConfig? override,
    }) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final history = MaskHistory(config: trail(100));
      await tester.pumpWidget(_at(10, 20, override: override));
      history.snapshot(0);
      await tester.pumpWidget(_at(300, 20, override: override));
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

      history.config = trail(40);
      expect(history.recent(1039), {before, after});
      expect(history.recent(1040), {after});
    });

    testWidgets('a zero window keeps only the newest position', (tester) async {
      final history = await moved(tester, atMs: 1000);

      history.config = trail(0);
      expect(history.recent(1000), {after});
    });

    testWidgets('keeps the newest position however old it is', (tester) async {
      final history = await moved(tester, atMs: 1000);

      expect(history.recent(60000), {after});
    });

    testWidgets(
      'a mask with an override trails by it, or by the config if it sets none',
      (tester) async {
        var history = await moved(tester, atMs: 1000, override: trail(40));
        expect(history.recent(1039), {before, after});
        expect(history.recent(1040), {after});

        history = await moved(tester, atMs: 1000, override: trail(250));
        history.snapshot(1200);
        expect(history.recent(1249), {before, after});
        expect(history.recent(1250), {after});

        history = await moved(
          tester,
          atMs: 1000,
          override: const PixeltraceMaskConfig(clipToVisible: false),
        );
        expect(history.recent(1099), {before, after});
        expect(history.recent(1100), {after});
      },
    );
  });
}
