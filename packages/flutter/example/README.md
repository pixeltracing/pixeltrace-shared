# pixeltrace_flutter example

A small app that streams its UI to Pixeltrace by wrapping itself in a
[`Pixeltrace`] widget. It is dressed up as the billing screen of a made-up
product, with the sensitive parts masked.

See [`lib/main.dart`](lib/main.dart) for the integration: everything that
touches Pixeltrace is there. `lib/ui/` is styling only and `lib/data.dart` is
sample data; neither is needed to follow the example.

The bar at the bottom of the screen stops the recording and starts a new one.

## Running

Run with Chrome, passing your project key:

```sh
flutter run -d chrome --dart-define=PIXELTRACE_PROJECT_KEY=your-project-key
```

To run against another deployment, add:

```sh
--dart-define=PIXELTRACE_ENDPOINT=https://ingest.example.com
```

[`Pixeltrace`]: ../lib/pixeltrace_flutter.dart

## Benchmark

`lib/bench.dart` measures what recording costs the host app. It runs a scripted
workload with and without the SDK, a fresh page load per run,
and ends with a button that downloads the timings as JSON.

```sh
flutter build web --release -t lib/bench.dart
python3 -m http.server 8765 --directory build/web
```

Open `http://localhost:8765` in a headed browser on the machine under test.
