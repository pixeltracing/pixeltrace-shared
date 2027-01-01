## 0.0.3

- Add pointer events: `PointerEvent`, `FramePoint`, `PointerExit`.
- Add `SessionLimits.pointer_samples_per_second`.
- Add `pixeltrace.recording.v1.PointerSamples`, the format of a recording's
  persisted pointer record.

## 0.0.2

- Stop bundling the protobuf well-known types (`google/protobuf/*.pb.dart`).
  since we're using `package:protobuf`

## 0.0.1

Initial release.

- Generated Dart protobuf bindings and Connect clients for the Pixeltrace API.
