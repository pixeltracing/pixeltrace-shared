/// How to read this example.
///
/// The setup is a fictional billing-style dashboard page. There is some PII
/// shown on screen in the form of user email addresses and their payment
/// information.
///
/// Start at the root `Pixeltrace()` widget in [ExampleApp]. Then, search for
/// the usages of [PixeltraceMask] to see how PII masking works.
///
/// The code in lib/ui/ is AI-written styling and demo widgets, you can read it
/// if you're curious but it contains no Pixeltrace-specific plumbing.
library;

import 'package:flutter/material.dart';
import 'package:pixeltrace_flutter/pixeltrace_flutter.dart';

import 'data.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';

const _kSiteKey = String.fromEnvironment(
  'PIXELTRACE_SITE_KEY',
  defaultValue: 'your-project-key',
);

const _kMaskColor = Color(0xFF93A19B);
const _kAppName = 'Marlow';

void main() {
  runApp(const ExampleApp());
}

class ExampleApp extends StatefulWidget {
  const ExampleApp({super.key});

  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  bool _recording = true;

  @override
  Widget build(BuildContext context) {
    // Wrapping the app in [Pixeltrace] streams the app to the Pixeltrace ingest
    // service.
    return Pixeltrace(
      serviceConfig: const PixeltraceServiceConfig(
        projectKey: _kSiteKey,
        endpoint: 'https://ingest.pixeltrace.dev',
      ),
      captureConfig: PixeltraceCaptureConfig(
        maskConfig: const PixeltraceMaskConfig(color: _kMaskColor),
        fps: 30,
        captureInDebugMode: true,
        captureEnabled: _recording,
      ),
      child: MaterialApp(
        title: _kAppName,
        debugShowCheckedModeBanner: false,
        theme: appTheme,
        home: TeamPage(
          recording: _recording,
          onRecordingChanged: (value) => setState(() => _recording = value),
        ),
      ),
    );
  }
}

/// The billing screen of a made-up product. What matters here is the
/// [PixeltraceMask]s: each one covers its child in the recording, while the app
/// itself looks the same with or without them.
class TeamPage extends StatefulWidget {
  final bool recording;
  final ValueChanged<bool> onRecordingChanged;

  const TeamPage({
    required this.recording,
    required this.onRecordingChanged,
    super.key,
  });

  @override
  State<TeamPage> createState() => _TeamPageState();
}

class _TeamPageState extends State<TeamPage> {
  static const _kSeatPrice = 12;

  int _seats = 5;
  bool _live = false;

  @override
  Widget build(BuildContext context) {
    return PageFrame(
      appName: _kAppName,
      title: 'Team & billing',
      subtitle: 'Manage seats, payment and the people on your plan.',
      panels: [
        SeatsPanel(
          seats: _seats,
          caption: '\$${_seats * _kSeatPrice} per month',
          onRemove: _seats > 1 ? () => setState(() => _seats--) : null,
          onAdd: () => setState(() => _seats++),
        ),
        const PaymentCard(
          holder: 'Dana Whitfield',
          expires: '08/29',
          // Mask the credit card number. A rounded mask leaves the corners of
          // the child's box showing, so we inflate it to keep the text out.
          number: PixeltraceMask(
            shape: PixeltraceStadiumMaskShape(),
            inflate: EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            child: Text('4242 4242 4242 4242'),
          ),
        ),
        RevenuePanel(
          live: _live,
          onLiveChanged: (value) => setState(() => _live = value),
          // Mask the revenue number.
          amount: PixeltraceMask(
            shape: const PixeltraceRoundedMaskShape(
              BorderRadius.all(Radius.circular(10)),
            ),
            inflate: const EdgeInsets.symmetric(horizontal: 8),
            child: RevenueTicker(running: _live),
          ),
        ),
      ],
      listTitle: 'Members',
      itemCount: memberCount,
      itemBuilder: (context, index) {
        final member = memberAt(index);
        return MemberTile(
          name: member.name,
          role: member.role,
          highlightRole: member.role != 'Member',
          // Mask user avatar (maybe a picture of them).
          avatar: PixeltraceMask(
            shape: const PixeltraceStadiumMaskShape(),
            child: Avatar(name: member.name, index: index),
          ),
          // Mask the user's email address.
          email: PixeltraceMask(
            shape: const PixeltraceRoundedMaskShape(
              BorderRadius.all(Radius.circular(6)),
            ),
            inflate: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: Text(member.email),
          ),
        );
      },
      footer: RecordingBar(
        recording: widget.recording,
        onChanged: widget.onRecordingChanged,
      ),
    );
  }
}
