import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pixeltrace_flutter/src/internal/frame_pacer.dart';

/// Capture times for [seconds] of display frames at [hz], each arriving up to
/// [jitterMs] early or late and rounded to a whole millisecond, as Firefox
/// and Safari report them.
List<double> _captures({
  required double hz,
  required int fps,
  double jitterMs = 1,
  int seconds = 10,
}) {
  final random = Random(7);
  final pacer = FramePacer();
  final taken = <double>[];
  for (var i = 0; i < hz * seconds; i++) {
    final now = (i * 1000 / hz + (random.nextDouble() * 2 - 1) * jitterMs)
        .roundToDouble();
    if (pacer.take(now, fps)) {
      taken.add(now);
    }
  }
  return taken;
}

List<double> _gaps(List<double> times) => [
  for (var i = 1; i < times.length; i++) times[i] - times[i - 1],
];

void main() {
  test('30 fps on a jittery 60 Hz display takes every other frame', () {
    final taken = _captures(hz: 60, fps: 30);
    expect(taken.length, inInclusiveRange(299, 301));
    expect(_gaps(taken).every((g) => g >= 30 && g <= 37), isTrue);
  });

  test('30 fps holds on 120 Hz and 144 Hz displays', () {
    for (final hz in [120.0, 144.0]) {
      final taken = _captures(hz: hz, fps: 30);
      expect(taken.length, inInclusiveRange(297, 303), reason: '$hz Hz');
      expect(_gaps(taken).every((g) => g >= 24 && g <= 43), isTrue);
    }
  });

  test('a display slower than the ceiling is captured in full', () {
    expect(_captures(hz: 24, fps: 30).length, 240);
  });

  test('after stillness, capture resumes at once and without a burst', () {
    final pacer = FramePacer();
    expect(pacer.take(0, 30), isTrue);
    expect(pacer.take(5000, 30), isTrue);
    expect(pacer.take(5017, 30), isFalse);
    expect(pacer.take(5033, 30), isTrue);
  });

  test('no ceiling takes everything', () {
    expect(_captures(hz: 60, fps: 0).length, 600);
  });
}
