# pixeltrace_flutter example

A minimal app that streams its UI to Pixeltrace by wrapping itself in a
[`Pixeltrace`] widget. See [`lib/main.dart`](lib/main.dart) for the integration.

## Running

Run with Chrome, passing your project key:

```sh
flutter run -d chrome --dart-define=PIXELTRACE_PROJECT_KEY=your-project-key
```

To run against another deployment, or to start on the WebCodecs path, add:

```sh
--dart-define=PIXELTRACE_ENDPOINT=https://ingest.example.com
--dart-define=PIXELTRACE_TRANSPORT=webcodecs
```

[`Pixeltrace`]: ../lib/pixeltrace_flutter.dart

## Benchmark

`lib/bench.dart` measures what recording costs the host app. It runs a scripted
workload with no SDK, with WebRTC and with WebCodecs, a fresh page load per run,
and ends with a button that downloads the timings as JSON.

```sh
flutter build web --release -t lib/bench.dart
python3 -m http.server 8765 --directory build/web
```

Open `http://localhost:8765` in a headed browser on the machine under test.
