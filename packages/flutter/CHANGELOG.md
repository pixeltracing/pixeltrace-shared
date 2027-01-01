## 0.0.6

- Add `PixeltraceCaptureConfig.maskConfig`.
- A moving mask now trails by time, not by a number of frames.
- Add `PixeltraceMask.shape`, to mask a rounded rectangle or a pill instead of
  the child's whole box.
- Add `PixeltraceMaskConfig.color` to choose the fill.
- Add `PixeltraceMask.inflate`.
- Add clip handling, disable with `PixeltraceMaskConfig.clipToVisible`.
- Add `PixeltraceMask.configOverride`, a `PixeltraceMaskConfig` for one mask.
- A rotated child now displays a rotated mask, not the AABB.
- Record pointer locations and presses.

## 0.0.5

- Send video in shorter pieces while a session is being watched live, so the
  live view runs about a second behind. Unwatched sessions are unaffected.

## 0.0.4

- Remove `transport` argument of `PixeltraceServiceConfig` and the
  `PixeltraceTransport` enum.
- Recording via WebCodecs. Remove dependency on `pixeltrace_rtc`.
- Improve frame rate capture
- Improve session ending

## 0.0.3

- Send the session token the ingest service now requires on every call after
  the first `Establish`, and in the close beacon. Earlier versions are rejected
  by the service.

## 0.0.2

- Depend on `pixeltrace_proto` 0.0.2 and `pixeltrace_rtc` 0.0.2.

## 0.0.1

Initial release.

- `Pixeltrace` widget that connects, establishes a WebRTC ingest session, and
  starts a capture for the app's view.
- Web capture of the Flutter render canvas at a configurable frame rate.
- Non-web platforms are supported at build time as no-ops; recording is only
  functional for web builds.
