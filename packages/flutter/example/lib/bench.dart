// Measures what recording costs the host app. Runs a fixed, scripted workload
// under three conditions (no SDK, WebRTC, WebCodecs), each run in a fresh page
// load, and offers the collected timings as one JSON file.
//
//   flutter build web --release -t lib/bench.dart

import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:pixeltrace_flutter/pixeltrace_flutter.dart';
import 'package:web/web.dart' as web;

const _kStateKey = 'pixeltrace-bench';
const _kConditions = ['none', 'webrtc', 'webcodecs'];
const _kScenarios = ['idle', 'animation', 'scroll', 'burst'];

/// Lets the SDK connect and the engine warm up before anything is measured.
const _kWarmup = Duration(seconds: 6);

/// Stillness after each scenario. Frame timings are delivered in batches up to
/// a second late, and this keeps a late batch in the scenario that made it.
const _kSettle = Duration(milliseconds: 1500);

void main() {
  final state = _loadState();
  runApp(switch (state) {
    null => const _Shell(child: _Setup()),
    _ when (state['next'] as int) < (state['plan'] as List).length => _Run(
      state: state,
    ),
    _ => _Shell(child: _Results(state: state)),
  });
}

Map<String, dynamic>? _loadState() {
  final raw = web.window.sessionStorage.getItem(_kStateKey);
  return raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
}

void _saveState(Map<String, dynamic> state) =>
    web.window.sessionStorage.setItem(_kStateKey, jsonEncode(state));

void _reset() {
  web.window.sessionStorage.removeItem(_kStateKey);
  web.window.location.reload();
}

class _Shell extends StatelessWidget {
  final Widget child;
  const _Shell({required this.child});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Pixeltrace benchmark',
    theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
    home: Scaffold(
      appBar: AppBar(title: const Text('Pixeltrace benchmark')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(padding: const EdgeInsets.all(24), child: child),
        ),
      ),
    ),
  );
}

class _Setup extends StatefulWidget {
  const _Setup();

  @override
  State<_Setup> createState() => _SetupState();
}

class _SetupState extends State<_Setup> {
  final _key = TextEditingController();
  final _endpoint = TextEditingController(
    text: 'https://ingest-wc.pixeltrace.dev',
  );
  final _label = TextEditingController(text: 'no throttling');
  final _repetitions = TextEditingController(text: '5');
  final _seconds = TextEditingController(text: '10');

  void _start() {
    final repetitions = int.parse(_repetitions.text);
    // Rotating the order each repetition spreads thermal drift and background
    // noise evenly over the conditions.
    final plan = [
      for (var r = 0; r < repetitions; r++)
        for (var c = 0; c < _kConditions.length; c++)
          _kConditions[(c + r) % _kConditions.length],
    ];
    _saveState({
      'projectKey': _key.text.trim(),
      'endpoint': _endpoint.text.trim(),
      'label': _label.text.trim(),
      'scenarioSeconds': int.parse(_seconds.text),
      'plan': plan,
      'next': 0,
      'environment': _environment(),
      'runs': <Object>[],
    });
    web.window.location.reload();
  }

  @override
  Widget build(BuildContext context) {
    final perRun =
        _kWarmup.inSeconds +
        _kScenarios.length *
            ((int.tryParse(_seconds.text) ?? 0) + _kSettle.inSeconds + 1);
    final total =
        perRun * (int.tryParse(_repetitions.text) ?? 0) * _kConditions.length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _key,
          decoration: const InputDecoration(labelText: 'Project key'),
          onChanged: (_) => setState(() {}),
        ),
        TextField(
          controller: _endpoint,
          decoration: const InputDecoration(labelText: 'Ingest endpoint'),
        ),
        TextField(
          controller: _label,
          decoration: const InputDecoration(
            labelText: 'Label for this pass (for example "4x CPU throttle")',
          ),
        ),
        TextField(
          controller: _repetitions,
          decoration: const InputDecoration(
            labelText: 'Repetitions per condition',
          ),
          onChanged: (_) => setState(() {}),
        ),
        TextField(
          controller: _seconds,
          decoration: const InputDecoration(labelText: 'Seconds per scenario'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 24),
        Text(
          'About ${(total / 60).ceil()} minutes. Keep this tab in front and '
          'leave the machine alone until the results screen appears.',
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _key.text.trim().isEmpty ? null : _start,
          child: const Text('Run'),
        ),
      ],
    );
  }
}

class _Results extends StatelessWidget {
  final Map<String, dynamic> state;
  const _Results({required this.state});

  String get _json => jsonEncode({...state}..remove('projectKey'));

  void _download() {
    final blob = web.Blob(
      [_json.toJS].toJS,
      web.BlobPropertyBag(type: 'application/json'),
    );
    final url = web.URL.createObjectURL(blob);
    final stamp = DateTime.now().toIso8601String().replaceAll(':', '-');
    (web.document.createElement('a') as web.HTMLAnchorElement)
      ..href = url
      ..download = 'pixeltrace-bench-$stamp.json'
      ..click();
    web.URL.revokeObjectURL(url);
  }

  @override
  Widget build(BuildContext context) {
    final runs = state['runs'] as List;
    final hidden = runs.where((r) => (r as Map)['hidden'] == true).length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Done: ${runs.length} runs.',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        if (hidden > 0)
          Text(
            '$hidden runs had the tab hidden at some point and will be '
            'discarded in the analysis.',
          ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _download,
          child: const Text('Download results'),
        ),
        const SizedBox(height: 8),
        TextButton(onPressed: _reset, child: const Text('Start over')),
      ],
    );
  }
}

/// One run: a condition, measured over every scenario, then a reload into the
/// next one. A page load per run means no run inherits another's SDK state.
class _Run extends StatefulWidget {
  final Map<String, dynamic> state;
  const _Run({required this.state});

  @override
  State<_Run> createState() => _RunState();
}

class _RunState extends State<_Run> with SingleTickerProviderStateMixin {
  late final String _condition =
      (widget.state['plan'] as List)[widget.state['next'] as int] as String;
  late final _ticker = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );
  final _scroll = ScrollController();
  final _errors = _ErrorLog();
  final _probe = _Probe();

  var _scenario = 'warmup';

  @override
  void initState() {
    super.initState();
    unawaited(_script());
  }

  Future<void> _script() async {
    final seconds = widget.state['scenarioSeconds'] as int;
    final length = Duration(seconds: seconds);
    _probe.start();

    _ticker.repeat();
    await Future<void>.delayed(_kWarmup);
    _ticker.stop();

    final scenarios = <String, Object>{};
    for (final scenario in _kScenarios) {
      setState(() => _scenario = scenario);
      await Future<void>.delayed(const Duration(seconds: 1));
      _probe.open();
      switch (scenario) {
        case 'animation':
          _ticker.repeat();
          await Future<void>.delayed(length);
          _ticker.stop();
        case 'scroll':
          final half = length ~/ 2;
          final end = _scroll.position.maxScrollExtent;
          await _scroll.animateTo(end, duration: half, curve: Curves.linear);
          await _scroll.animateTo(0, duration: half, curve: Curves.linear);
        case 'burst':
          for (var i = 0; i < seconds ~/ 3; i++) {
            _ticker.repeat();
            await Future<void>.delayed(const Duration(seconds: 1));
            _ticker.stop();
            await Future<void>.delayed(const Duration(seconds: 2));
          }
        default:
          await Future<void>.delayed(length);
      }
      await Future<void>.delayed(_kSettle);
      scenarios[scenario] = _probe.close();
    }

    final state = widget.state;
    (state['runs'] as List).add({
      'condition': _condition,
      'index': state['next'],
      'hidden': _probe.wasHidden,
      'sdkErrors': _errors.messages,
      'ingestRequests': _probe.requestsTo(state['endpoint'] as String),
      'scenarios': scenarios,
    });
    state['next'] = (state['next'] as int) + 1;
    _saveState(state);
    web.window.location.reload();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.state['plan'] as List;
    final app = MaterialApp(
      title: 'Pixeltrace benchmark',
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: Scaffold(
        appBar: AppBar(
          title: Text(
            'Run ${(widget.state['next'] as int) + 1} of ${plan.length}: '
            '$_condition, $_scenario',
          ),
          actions: [TextButton(onPressed: _reset, child: const Text('Abort'))],
        ),
        body: switch (_scenario) {
          'scroll' => _Feed(controller: _scroll),
          'idle' => const Center(child: Text('Nothing is moving.')),
          _ => _Swarm(animation: _ticker),
        },
      ),
    );
    if (_condition == 'none') {
      return app;
    }
    return Pixeltrace(
      serviceConfig: PixeltraceServiceConfig(
        projectKey: widget.state['projectKey'] as String,
        endpoint: widget.state['endpoint'] as String,
        transport: _condition == 'webcodecs'
            ? PixeltraceTransport.webcodecs
            : PixeltraceTransport.webrtc,
      ),
      captureConfig: const PixeltraceCaptureConfig(
        fps: 30,
        captureInDebugMode: true,
      ),
      errorSink: _errors,
      child: app,
    );
  }
}

/// A grid of tiles that all repaint every frame.
class _Swarm extends StatelessWidget {
  final Animation<double> animation;
  const _Swarm({required this.animation});

  @override
  Widget build(BuildContext context) => GridView.count(
    crossAxisCount: 16,
    physics: const NeverScrollableScrollPhysics(),
    children: [
      for (var i = 0; i < 192; i++)
        AnimatedBuilder(
          animation: animation,
          builder: (context, _) {
            final phase = animation.value * 2 * math.pi + i * 0.37;
            return Transform.rotate(
              angle: phase,
              child: Container(
                margin: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: HSVColor.fromAHSV(
                    1,
                    (phase * 57.3) % 360,
                    0.6,
                    0.9,
                  ).toColor(),
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            );
          },
        ),
    ],
  );
}

class _Feed extends StatelessWidget {
  final ScrollController controller;
  const _Feed({required this.controller});

  @override
  Widget build(BuildContext context) => ListView.builder(
    controller: controller,
    itemCount: 400,
    itemBuilder: (context, i) => Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Colors.primaries[i % Colors.primaries.length],
          child: Text('${i % 100}'),
        ),
        title: Text('Order #${10000 + i * 7} for customer ${i * 13 % 997}'),
        subtitle: Text(
          'Shipped in ${i % 9 + 1} days. ${'Fragile. ' * (i % 4)}'
          'Reference ${(i * 2654435761) % 1000000}.',
        ),
        trailing: Icon(i.isEven ? Icons.check_circle : Icons.schedule),
      ),
    ),
  );
}

class _ErrorLog extends PixeltraceErrorSink {
  final messages = <String>[];

  @override
  void report(Object error, StackTrace stack) {
    if (messages.length < 20) {
      messages.add(error.toString());
    }
  }
}

/// Collects, between [open] and [close]: Flutter's per-frame build and raster
/// times, the browser's actual frame cadence, and its long animation frames.
class _Probe {
  final _build = <int>[];
  final _raster = <int>[];
  final _cadence = <int, int>{};
  final _slowFrames = <double>[];
  final _longFrames = <List<num>>[];

  var _open = false;
  double? _lastFrame;
  bool wasHidden = false;

  void start() {
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    web.window.requestAnimationFrame(_onAnimationFrame.toJS);
    web.document.addEventListener(
      'visibilitychange',
      ((web.Event _) {
        wasHidden = wasHidden || web.document.hidden;
      }).toJS,
    );
    wasHidden = web.document.hidden;

    // Not in every browser, and observing an unsupported type throws.
    try {
      web.PerformanceObserver(
        ((web.PerformanceObserverEntryList list, JSAny _) {
          if (!_open) return;
          for (final entry in list.getEntries().toDart) {
            final blocking = (entry as JSObject).getProperty<JSNumber?>(
              'blockingDuration'.toJS,
            );
            _longFrames.add([
              _round(entry.duration),
              _round(blocking?.toDartDouble ?? 0),
            ]);
          }
        }).toJS,
      ).observe(web.PerformanceObserverInit(type: 'long-animation-frame'));
    } catch (_) {}
  }

  void open() {
    _build.clear();
    _raster.clear();
    _cadence.clear();
    _slowFrames.clear();
    _longFrames.clear();
    _lastFrame = null;
    _open = true;
  }

  Map<String, Object> close() {
    _open = false;
    return {
      // Microseconds, one entry per Flutter frame.
      'buildUs': [..._build],
      'rasterUs': [..._raster],
      // Milliseconds between browser frames, as a histogram, with every gap
      // over 50 ms also listed exactly.
      'cadenceMsHistogram': {
        for (final e in _cadence.entries) '${e.key}': e.value,
      },
      'slowFramesMs': [..._slowFrames],
      // [duration, blockingDuration] in milliseconds.
      'longAnimationFrames': [..._longFrames],
    };
  }

  /// Requests the page made to [endpoint], as evidence that a recording
  /// actually started: without it, a run that silently failed to record would
  /// read as one with no overhead.
  List<Object> requestsTo(String endpoint) => [
    for (final entry
        in web.window.performance.getEntriesByType('resource').toDart)
      if (entry.name.startsWith(endpoint))
        {
          'path': Uri.parse(entry.name).path,
          'status':
              (entry as JSObject)
                  .getProperty<JSNumber?>('responseStatus'.toJS)
                  ?.toDartInt ??
              0,
        },
  ];

  void _onTimings(List<FrameTiming> timings) {
    if (!_open) return;
    for (final t in timings) {
      _build.add(t.buildDuration.inMicroseconds);
      _raster.add(t.rasterDuration.inMicroseconds);
    }
  }

  void _onAnimationFrame(double now) {
    final last = _lastFrame;
    if (_open && last != null) {
      final gap = now - last;
      _cadence.update(gap.round(), (n) => n + 1, ifAbsent: () => 1);
      if (gap > 50) {
        _slowFrames.add(_round(gap));
      }
    }
    _lastFrame = _open ? now : null;
    web.window.requestAnimationFrame(_onAnimationFrame.toJS);
  }
}

double _round(num ms) => (ms * 10).round() / 10;

Map<String, Object?> _environment() {
  final navigator = web.window.navigator as JSObject;
  String? gpu;
  try {
    final gl = (web.document.createElement('canvas') as web.HTMLCanvasElement)
        .getContext('webgl');
    final info = gl?.callMethod<JSObject?>(
      'getExtension'.toJS,
      'WEBGL_debug_renderer_info'.toJS,
    );
    if (gl != null && info != null) {
      gpu = gl
          .callMethod<JSString?>(
            'getParameter'.toJS,
            info.getProperty('UNMASKED_RENDERER_WEBGL'.toJS),
          )
          ?.toDart;
    }
  } catch (_) {}
  return {
    'userAgent': web.window.navigator.userAgent,
    'cores': web.window.navigator.hardwareConcurrency,
    'deviceMemoryGb': navigator
        .getProperty<JSNumber?>('deviceMemory'.toJS)
        ?.toDartDouble,
    'devicePixelRatio': web.window.devicePixelRatio,
    'viewport': [web.window.innerWidth, web.window.innerHeight],
    'gpu': gpu,
    'startedAt': DateTime.now().toUtc().toIso8601String(),
  };
}
