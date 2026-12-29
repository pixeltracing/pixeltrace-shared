/// Picks which display frames get captured, to hold an average frame rate on
/// a display that refreshes faster.
///
/// Paced against a schedule, not against the previous capture. Display frames
/// arrive a millisecond or two early or late, so asking "has a full interval
/// passed since the last capture" rejects about half the frames it should
/// take, and 30 fps on a 60 Hz display comes out as an uneven 23.
class FramePacer {
  double _dueMs = double.negativeInfinity;

  /// How early a display frame may be and still fill its slot. Wider than
  /// display jitter and timer rounding, narrower than one frame at 144 Hz.
  static const _kSlackMs = 3.0;

  void reset() => _dueMs = double.negativeInfinity;

  /// Whether the display frame at [nowMs] should be captured, at [fps].
  bool take(double nowMs, int fps) {
    if (fps <= 0) {
      return true;
    }
    if (nowMs < _dueMs - _kSlackMs) {
      return false;
    }
    final gapMs = 1000 / fps;
    // Once a whole interval late (the screen was still), restart from now
    // rather than capture a burst to catch the schedule up.
    _dueMs = nowMs - _dueMs >= gapMs ? nowMs + gapMs : _dueMs + gapMs;
    return true;
  }
}
