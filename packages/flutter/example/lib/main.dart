import 'package:flutter/material.dart';
import 'package:pixeltrace_flutter/pixeltrace_flutter.dart';

const _kProjectKey = String.fromEnvironment(
  'PIXELTRACE_PROJECT_KEY',
  defaultValue: 'your-project-key',
);

// Defaults to production; override to try the example against another
// deployment.
const _kEndpoint = String.fromEnvironment(
  'PIXELTRACE_ENDPOINT',
  defaultValue: 'https://ingest.pixeltrace.dev',
);

void main() {
  runApp(const ExampleApp());
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Wrapping the app in [Pixeltrace] streams the app to the Pixeltrace ingest
    // service.
    return Pixeltrace(
      serviceConfig: const PixeltraceServiceConfig(
        projectKey: _kProjectKey,
        endpoint: _kEndpoint,
      ),
      // Capture is off in debug builds by default; the example is run in debug
      // mode, so opt in explicitly.
      captureConfig: const PixeltraceCaptureConfig(
        fps: 30,
        captureInDebugMode: true,
      ),
      child: MaterialApp(
        title: 'Pixeltrace Example',
        theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
        home: const CounterPage(),
      ),
    );
  }
}

class CounterPage extends StatefulWidget {
  const CounterPage({super.key});

  @override
  State<CounterPage> createState() => _CounterPageState();
}

class _CounterPageState extends State<CounterPage> {
  int _count = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pixeltrace Example')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('This screen is being streamed to Pixeltrace.'),
            const SizedBox(height: 16),
            Text('$_count', style: Theme.of(context).textTheme.displayMedium),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => setState(() => _count++),
        child: const Icon(Icons.add),
      ),
    );
  }
}
