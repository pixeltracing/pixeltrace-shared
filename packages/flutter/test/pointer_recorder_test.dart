import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixeltrace_flutter/src/internal/fit.dart';
import 'package:pixeltrace_flutter/src/internal/pointer_recorder.dart';

typedef _Event = (PointerEventKind kind, double atMs, double x, double y);

void main() {
  late List<_Event> events;
  late PointerRecorder recorder;
  var nowMs = 0.0;

  /// A recorder whose frame is exactly the test view.
  PointerRecorder recorderFor(
    WidgetTester tester, {
    int samplesPerSecond = 20,
  }) {
    final size = tester.view.physicalSize;
    const frame = FitRect(left: 0, top: 0, width: 1, height: 1);
    return PointerRecorder(
      locate: (p) => pointInFit(
        frame,
        srcWidth: size.width,
        srcHeight: size.height,
        dstWidth: 1,
        dstHeight: 1,
        x: p.dx,
        y: p.dy,
      ),
      nowMs: () => nowMs,
      onEvent: (kind, atMs, x, y) => events.add((kind, atMs, x, y)),
    )..samplesPerSecond = samplesPerSecond;
  }

  Future<TestGesture> mouseAt(WidgetTester tester, Offset at) async {
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: at);
    return mouse;
  }

  setUp(() {
    events = [];
    nowMs = 0;
  });

  tearDown(() => recorder.stop());

  testWidgets('reports where the mouse is, as fractions of the frame', (
    tester,
  ) async {
    recorder = recorderFor(tester)..start();
    final mouse = await mouseAt(tester, Offset.zero);
    await mouse.moveTo(const Offset(200, 150));
    expect(events, [(PointerEventKind.location, 0, 0.25, 0.25)]);
  });

  testWidgets('sees the mouse over a dialog', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => const Dialog.fullscreen(child: Text('dialog')),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('dialog'), findsOneWidget);

    recorder = recorderFor(tester)..start();
    final mouse = await mouseAt(tester, Offset.zero);
    await mouse.moveTo(const Offset(400, 300));
    await mouse.down(const Offset(400, 300));
    await mouse.up();
    expect(events, [
      (PointerEventKind.location, 0, 0.5, 0.5),
      (PointerEventKind.down, 0, 0.5, 0.5),
      (PointerEventKind.up, 0, 0.5, 0.5),
    ]);
  });

  testWidgets('holds locations to the sample rate, and ends on the last one', (
    tester,
  ) async {
    recorder = recorderFor(tester)..start();
    final mouse = await mouseAt(tester, Offset.zero);
    await mouse.moveTo(const Offset(80, 0));
    nowMs = 10;
    await mouse.moveTo(const Offset(160, 0));
    nowMs = 20;
    await mouse.moveTo(const Offset(240, 0));
    expect(events, hasLength(1));

    nowMs = 50;
    await tester.pump(const Duration(milliseconds: 50));
    expect(events, [
      (PointerEventKind.location, 0, 0.1, 0),
      (PointerEventKind.location, 20, 0.3, 0),
    ]);

    // The interval is counted from when the held one went out.
    nowMs = 90;
    await mouse.moveTo(const Offset(320, 0));
    expect(events, hasLength(2));
    nowMs = 100;
    await mouse.moveTo(const Offset(400, 0));
    expect(events.last, (PointerEventKind.location, 100, 0.5, 0));
  });

  testWidgets('reports a held location ahead of a press', (tester) async {
    recorder = recorderFor(tester)..start();
    final mouse = await mouseAt(tester, Offset.zero);
    await mouse.moveTo(const Offset(80, 0));
    nowMs = 10;
    await mouse.moveTo(const Offset(400, 300));
    nowMs = 12;
    await mouse.down(const Offset(400, 300));
    expect(events.skip(1), [
      (PointerEventKind.location, 10, 0.5, 0.5),
      (PointerEventKind.down, 12, 0.5, 0.5),
    ]);
  });

  testWidgets('reports a touch as a down and an up, with no locations', (
    tester,
  ) async {
    recorder = recorderFor(tester)..start();
    final finger = await tester.startGesture(const Offset(400, 300));
    await finger.moveTo(const Offset(600, 300));
    await finger.cancel();
    expect(events, [
      (PointerEventKind.down, 0, 0.5, 0.5),
      (PointerEventKind.up, 0, 0.75, 0.5),
    ]);
  });

  testWidgets('reports presses but no locations at a rate of zero', (
    tester,
  ) async {
    recorder = recorderFor(tester, samplesPerSecond: 0)..start();
    final mouse = await mouseAt(tester, Offset.zero);
    await mouse.moveTo(const Offset(400, 300));
    await mouse.down(const Offset(400, 300));
    expect(events, [(PointerEventKind.down, 0, 0.5, 0.5)]);
  });

  testWidgets('ignores locations outside the view, but keeps a press there', (
    tester,
  ) async {
    recorder = recorderFor(tester)..start();
    final mouse = await mouseAt(tester, Offset.zero);
    await mouse.moveTo(const Offset(900, 300));
    await mouse.down(const Offset(900, 300));
    expect(events, [(PointerEventKind.down, 0, 1, 0.5)]);
  });

  testWidgets('reports an exit once, and only for a pointer that was shown', (
    tester,
  ) async {
    recorder = recorderFor(tester)..start();
    recorder.exit();
    expect(events, isEmpty);

    final mouse = await mouseAt(tester, Offset.zero);
    await mouse.moveTo(const Offset(80, 0));
    nowMs = 10;
    await mouse.moveTo(const Offset(400, 300));
    nowMs = 15;
    recorder.exit();
    recorder.exit();
    expect(events.skip(1), [
      (PointerEventKind.location, 10, 0.5, 0.5),
      (PointerEventKind.exit, 15, 0, 0),
    ]);

    // Shown again by the next location, even where it last was.
    nowMs = 500;
    await mouse.moveTo(const Offset(400, 300));
    expect(events.last, (PointerEventKind.location, 500, 0.5, 0.5));
  });

  testWidgets('reports nothing once stopped', (tester) async {
    recorder = recorderFor(tester)..start();
    final mouse = await mouseAt(tester, Offset.zero);
    await mouse.moveTo(const Offset(80, 0));
    nowMs = 10;
    await mouse.moveTo(const Offset(160, 0));
    recorder.stop();
    await tester.pump(const Duration(seconds: 1));
    await mouse.moveTo(const Offset(240, 0));
    recorder.exit();
    expect(events, hasLength(1));
  });
}
