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

// What the masks are filled with in the recording. The app never shows it.
const _kMaskColor = Color(0xFF334155);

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
              // A rounded mask leaves the corners of the child's box
              // showing, so the padding keeps the text out of them.
              PixeltraceMask(
                shape: PixeltraceStadiumMaskShape(),
                color: _kMaskColor,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  child: Text('4242 4242 4242 4242'),
                ),
              ),
            ],
          ),
          // Steady motion and scrolling, to see how each comes through in a
          // recording or a live view. The spinner and every third row are
          // masked, to see that a mask keeps up with what it covers.
          SwitchListTile(
            title: const Text('Animate'),
            value: _animate,
            onChanged: (value) => setState(() => _animate = value),
          ),
          SizedBox(
            height: 48,
            child: _animate
                ? const Center(
                    child: PixeltraceMask(
                      shape: PixeltraceStadiumMaskShape(),
                      color: _kMaskColor,
                      child: Padding(
                        padding: EdgeInsets.all(5),
                        child: CircularProgressIndicator(),
                      ),
                    ),
                  )
                : null,
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.builder(
              itemCount: 100,
              itemBuilder: (context, index) =>
                  _Row(number: index + 1, masked: index % 3 == 0),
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

class _Row extends StatelessWidget {
  final int number;
  final bool masked;

  const _Row({required this.number, required this.masked});

  @override
  Widget build(BuildContext context) {
    final avatar = CircleAvatar(child: Text('$number'));
    final email = Text('user$number@example.com');
    return ListTile(
      leading: masked
          ? PixeltraceMask(
              shape: const PixeltraceStadiumMaskShape(),
              color: _kMaskColor,
              child: avatar,
            )
          : avatar,
      title: Text('Row $number'),
      subtitle: masked
          ? Align(
              alignment: Alignment.centerLeft,
              // Shifted back by the padding, so the email lines up with the
              // rows that are not masked.
              child: Transform.translate(
                offset: const Offset(-6, 0),
                child: PixeltraceMask(
                  shape: const PixeltraceRoundedMaskShape(
                    BorderRadius.all(Radius.circular(6)),
                  ),
                  color: _kMaskColor,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: email,
                  ),
                ),
              ),
            )
          : email,
    );
  }
}
