import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixeltrace_flutter/pixeltrace_flutter.dart';
import 'package:pixeltrace_flutter/src/internal/mask_registry.dart';

List<Rect> _collect() {
  final rects = <Rect>[];
  MaskRegistry.instance.collect(rects);
  return rects;
}

Widget _at(double left, double top, {Widget Function(Widget)? wrap}) {
  const mask = PixeltraceMask(child: SizedBox(width: 100, height: 40));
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
  testWidgets('a mask reports its rectangle in physical pixels', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_at(10, 20));

    expect(_collect(), [const Rect.fromLTWH(20, 40, 200, 80)]);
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

    expect(_collect(), [const Rect.fromLTWH(15, 27, 100, 40)]);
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
    const before = Rect.fromLTWH(10, 20, 100, 40);
    const after = Rect.fromLTWH(300, 20, 100, 40);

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
