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
  bool _animate = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pixeltrace Example')),
      body: Column(
        children: [
          const SizedBox(height: 16),
          const Text('This screen is being streamed to Pixeltrace.'),
          const SizedBox(height: 16),
          Text('$_count', style: Theme.of(context).textTheme.displayMedium),
          const SizedBox(height: 8),
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('Card number: '),
              PixeltraceMask(child: Text('4242 4242 4242 4242')),
            ],
          ),
          // Steady motion and scrolling, to see how each comes through in a
          // recording or a live view. The spinner and every third row's email
          // are masked, to see that a mask keeps up with what it covers.
          SwitchListTile(
            title: const Text('Animate'),
            value: _animate,
            onChanged: (value) => setState(() => _animate = value),
          ),
          SizedBox(
            height: 48,
            child: _animate
                ? const Center(
                    child: PixeltraceMask(child: CircularProgressIndicator()),
                  )
                : null,
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.builder(
              itemCount: 100,
              itemBuilder: (context, index) => ListTile(
                leading: CircleAvatar(child: Text('${index + 1}')),
                title: Text('Row ${index + 1}'),
                subtitle: index % 3 == 0
                    ? PixeltraceMask(
                        child: Text('user${index + 1}@example.com'),
                      )
                    : Text('user${index + 1}@example.com'),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => setState(() => _count++),
        child: const Icon(Icons.add),
      ),
    );
  }
}
