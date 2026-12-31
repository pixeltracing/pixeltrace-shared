import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

const _kWideBreakpoint = 880.0;
const _kPanelRadius = BorderRadius.all(Radius.circular(18));
const _kPanelDecoration = BoxDecoration(
  color: AppColors.surface,
  borderRadius: _kPanelRadius,
  border: Border.fromBorderSide(BorderSide(color: AppColors.line)),
);

/// Room left under scrolling content so its end clears the floating footer.
const _kFooterClearance = 96.0;

/// The page: a header, a set of panels and a long list. Side by side on a wide
/// window, one scrolling column on a narrow one, with [footer] floating over
/// the bottom edge either way.
class PageFrame extends StatelessWidget {
  final String appName;
  final String title;
  final String subtitle;
  final List<Widget> panels;
  final String listTitle;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final Widget footer;

  const PageFrame({
    required this.appName,
    required this.title,
    required this.subtitle,
    required this.panels,
    required this.listTitle,
    required this.itemCount,
    required this.itemBuilder,
    required this.footer,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          LayoutBuilder(
            builder: (context, constraints) =>
                constraints.maxWidth >= _kWideBreakpoint
                ? _wide(context)
                : _narrow(context),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(padding: const EdgeInsets.all(24), child: footer),
          ),
        ],
      ),
    );
  }

  Widget _wide(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Header(appName: appName, title: title, subtitle: subtitle),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 372,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.only(
                          bottom: _kFooterClearance,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 20,
                          children: panels,
                        ),
                      ),
                    ),
                    const SizedBox(width: 24),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 24),
                        child: Container(
                          decoration: _kPanelDecoration,
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _ListHeading(title: listTitle, count: itemCount),
                              Expanded(
                                child: ListView.builder(
                                  padding: const EdgeInsets.only(
                                    bottom: _kFooterClearance - 24,
                                  ),
                                  itemCount: itemCount,
                                  itemBuilder: itemBuilder,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _narrow(BuildContext context) {
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverMainAxisGroup(
            slivers: [
              SliverToBoxAdapter(
                child: _Header(
                  appName: appName,
                  title: title,
                  subtitle: subtitle,
                ),
              ),
              SliverList.separated(
                itemCount: panels.length,
                itemBuilder: (context, index) => panels[index],
                separatorBuilder: (context, index) =>
                    const SizedBox(height: 16),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 16)),
              DecoratedSliver(
                decoration: _kPanelDecoration,
                sliver: SliverMainAxisGroup(
                  slivers: [
                    SliverToBoxAdapter(
                      child: _ListHeading(title: listTitle, count: itemCount),
                    ),
                    SliverList.builder(
                      itemCount: itemCount,
                      itemBuilder: itemBuilder,
                    ),
                  ],
                ),
              ),
              const SliverToBoxAdapter(
                child: SizedBox(height: _kFooterClearance),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  final String appName;
  final String title;
  final String subtitle;

  const _Header({
    required this.appName,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 28, bottom: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: const BoxDecoration(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(13),
                    topRight: Radius.circular(13),
                    bottomLeft: Radius.circular(13),
                    bottomRight: Radius.circular(4),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(appName, style: AppText.wordmark),
            ],
          ),
          const SizedBox(height: 32),
          Text(title, style: AppText.title),
          const SizedBox(height: 6),
          Text(subtitle, style: AppText.subtitle),
        ],
      ),
    );
  }
}

class _ListHeading extends StatelessWidget {
  final String title;
  final int count;

  const _ListHeading({required this.title, required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          Text(title, style: AppText.label),
          const SizedBox(width: 8),
          _Chip(label: '$count'),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  final String label;
  final Widget? trailing;
  final Widget child;

  const _Panel({required this.label, required this.child, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: _kPanelDecoration,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
            child: SizedBox(
              height: 26,
              child: Row(
                children: [
                  Expanded(child: Text(label, style: AppText.label)),
                  ?trailing,
                ],
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final bool emphasized;

  const _Chip({required this.label, this.emphasized = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: emphasized ? AppColors.accentSoft : AppColors.paper,
        borderRadius: const BorderRadius.all(Radius.circular(99)),
      ),
      child: Text(
        label,
        style: emphasized
            ? AppText.chip.copyWith(color: AppColors.accent)
            : AppText.chip,
      ),
    );
  }
}

/// A tap target that reports hover to [builder], in place of the Material ink
/// effects. A null [onTap] disables it.
class _Pressable extends StatefulWidget {
  final VoidCallback? onTap;
  final Widget Function(BuildContext context, bool hovered) builder;

  const _Pressable({required this.onTap, required this.builder});

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: widget.builder(context, enabled && _hovered),
        ),
      ),
    );
  }
}

class SeatsPanel extends StatelessWidget {
  final int seats;
  final String caption;
  final VoidCallback? onRemove;
  final VoidCallback? onAdd;

  const SeatsPanel({
    required this.seats,
    required this.caption,
    required this.onRemove,
    required this.onAdd,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return _Panel(
      label: 'Seats',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$seats', style: AppText.figure),
                  const SizedBox(height: 2),
                  Text(caption, style: AppText.caption),
                ],
              ),
            ),
            _RoundButton(icon: Icons.remove_rounded, onTap: onRemove),
            const SizedBox(width: 10),
            _RoundButton(icon: Icons.add_rounded, filled: true, onTap: onAdd),
          ],
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  final IconData icon;
  final bool filled;
  final VoidCallback? onTap;

  const _RoundButton({
    required this.icon,
    required this.onTap,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    return _Pressable(
      onTap: onTap,
      builder: (context, hovered) => AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: switch ((filled, hovered)) {
            (true, false) => AppColors.ink,
            (true, true) => AppColors.deep,
            (false, false) => AppColors.surface,
            (false, true) => AppColors.paper,
          },
          shape: BoxShape.circle,
          border: filled ? null : Border.all(color: AppColors.line),
        ),
        child: Icon(
          icon,
          size: 22,
          color: filled
              ? AppColors.surface
              : onTap == null
              ? AppColors.line
              : AppColors.ink,
        ),
      ),
    );
  }
}

class PaymentCard extends StatelessWidget {
  final String holder;
  final String expires;

  /// The card number, styled by this widget.
  final Widget number;

  const PaymentCard({
    required this.holder,
    required this.expires,
    required this.number,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: const BoxDecoration(
        borderRadius: _kPanelRadius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.deepHighlight, AppColors.deep],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('Payment method', style: AppText.cardLabel),
              ),
              Container(
                width: 34,
                height: 24,
                decoration: BoxDecoration(
                  color: AppColors.onDeep.withValues(alpha: 0.16),
                  borderRadius: const BorderRadius.all(Radius.circular(6)),
                  border: Border.all(
                    color: AppColors.onDeep.withValues(alpha: 0.28),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 34),
          DefaultTextStyle.merge(style: AppText.cardNumber, child: number),
          const SizedBox(height: 26),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Cardholder', style: AppText.cardLabel),
                    Text(holder, style: AppText.cardValue),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Expires', style: AppText.cardLabel),
                  Text(expires, style: AppText.cardValue),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class RevenuePanel extends StatelessWidget {
  final bool live;
  final ValueChanged<bool> onLiveChanged;

  /// The headline figure, normally a [RevenueTicker].
  final Widget amount;

  const RevenuePanel({
    required this.live,
    required this.onLiveChanged,
    required this.amount,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return _Panel(
      label: 'Live revenue',
      trailing: _Toggle(value: live, onChanged: onLiveChanged),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
            child: FittedBox(fit: BoxFit.scaleDown, child: amount),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 2, 20, 0),
            child: Text(
              live ? 'Updating now' : 'Paused',
              style: AppText.caption,
            ),
          ),
          const SizedBox(height: 10),
          _RevenueChart(running: live),
        ],
      ),
    );
  }
}

/// An animation that loops while [running] and holds still otherwise.
mixin _LoopWhileRunning<T extends StatefulWidget>
    on SingleTickerProviderStateMixin<T> {
  bool get running;

  late final loop = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 8),
  );

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(T oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    loop.dispose();
    super.dispose();
  }

  void _sync() {
    if (running == loop.isAnimating) {
      return;
    }
    if (running) {
      loop.repeat();
    } else {
      loop.stop();
    }
  }
}

/// A dollar amount that keeps climbing while [running].
class RevenueTicker extends StatefulWidget {
  final bool running;

  const RevenueTicker({required this.running, super.key});

  @override
  State<RevenueTicker> createState() => _RevenueTickerState();
}

class _RevenueTickerState extends State<RevenueTicker>
    with SingleTickerProviderStateMixin, _LoopWhileRunning {
  final _random = math.Random(7);
  int _cents = 4821037;

  @override
  bool get running => widget.running;

  @override
  void initState() {
    super.initState();
    loop.addListener(() => setState(() => _cents += _random.nextInt(240)));
  }

  @override
  Widget build(BuildContext context) {
    final dollars = (_cents ~/ 100).toString();
    final grouped = [
      for (var i = 0; i < dollars.length; i++) ...[
        if (i > 0 && (dollars.length - i) % 3 == 0) ',',
        dollars[i],
      ],
    ].join();
    final cents = (_cents % 100).toString().padLeft(2, '0');
    return Text('\$$grouped.$cents', style: AppText.figure);
  }
}

class _RevenueChart extends StatefulWidget {
  final bool running;

  const _RevenueChart({required this.running});

  @override
  State<_RevenueChart> createState() => _RevenueChartState();
}

class _RevenueChartState extends State<_RevenueChart>
    with SingleTickerProviderStateMixin, _LoopWhileRunning {
  @override
  bool get running => widget.running;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 76,
      child: CustomPaint(painter: _WavePainter(loop), size: Size.infinite),
    );
  }
}

class _WavePainter extends CustomPainter {
  final Animation<double> phase;

  _WavePainter(this.phase) : super(repaint: phase);

  @override
  void paint(Canvas canvas, Size size) {
    // Every term completes a whole number of cycles per loop of [phase], so
    // the wave has no seam where the animation repeats.
    final t = phase.value * 2 * math.pi;
    double heightAt(double x) {
      final u = x / size.width * 2 * math.pi;
      final wave =
          math.sin(u * 1.1 + t) * 0.5 +
          math.sin(u * 2.3 - t * 2) * 0.3 +
          math.sin(u * 4.1 + t * 3) * 0.2;
      return size.height * (0.5 - wave * 0.3);
    }

    final line = Path()..moveTo(0, heightAt(0));
    for (var x = 4.0; x < size.width + 4; x += 4) {
      line.lineTo(x, heightAt(x));
    }
    final area = Path.from(line)
      ..lineTo(size.width + 4, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.accent.withValues(alpha: 0.22),
            AppColors.accent.withValues(alpha: 0),
          ],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..color = AppColors.accent,
    );
  }

  @override
  bool shouldRepaint(_WavePainter oldDelegate) => phase != oldDelegate.phase;
}

class _Toggle extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const _Toggle({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    const duration = Duration(milliseconds: 160);
    return Semantics(
      toggled: value,
      child: _Pressable(
        onTap: () => onChanged(!value),
        builder: (context, hovered) => AnimatedContainer(
          duration: duration,
          width: 44,
          height: 26,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: value
                ? AppColors.accent
                : hovered
                ? const Color(0xFFC9CCC4)
                : const Color(0xFFD8DAD3),
            borderRadius: const BorderRadius.all(Radius.circular(13)),
          ),
          child: AnimatedAlign(
            duration: duration,
            curve: Curves.easeOut,
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 20,
              height: 20,
              decoration: const BoxDecoration(
                color: AppColors.surface,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 3,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MemberTile extends StatelessWidget {
  final String name;
  final String role;

  /// Whether [role] stands out from the ordinary ones.
  final bool highlightRole;
  final Widget avatar;

  /// The member's email address, styled by this widget.
  final Widget email;

  const MemberTile({
    required this.name,
    required this.role,
    required this.highlightRole,
    required this.avatar,
    required this.email,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          avatar,
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: AppText.body,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                DefaultTextStyle.merge(
                  style: AppText.caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  child: email,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _Chip(label: role, emphasized: highlightRole),
        ],
      ),
    );
  }
}

class Avatar extends StatelessWidget {
  static const _palette = [
    (Color(0xFFE3F1EB), Color(0xFF1F7A5C)),
    (Color(0xFFFBE9D7), Color(0xFF9A5B13)),
    (Color(0xFFE4EAFB), Color(0xFF3B55A8)),
    (Color(0xFFF8E3EA), Color(0xFFA23B62)),
    (Color(0xFFECE7F7), Color(0xFF6546A6)),
  ];

  final String name;

  /// Picks the color, so neighbors in a list differ.
  final int index;

  const Avatar({required this.name, required this.index, super.key});

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = _palette[index % _palette.length];
    final initials = name.split(' ').map((part) => part[0]).join();
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: Text(initials, style: AppText.avatar.copyWith(color: foreground)),
    );
  }
}

/// The floating control that stops and restarts the recording. Not part of the
/// made-up product: it is here for demos.
class RecordingBar extends StatelessWidget {
  final bool recording;
  final ValueChanged<bool> onChanged;

  const RecordingBar({
    required this.recording,
    required this.onChanged,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 7, 7, 7),
      decoration: const BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.all(Radius.circular(99)),
        boxShadow: [
          BoxShadow(
            color: Color(0x3317211D),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: recording ? AppColors.recording : AppColors.muted,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              recording ? 'Recording with Pixeltrace' : 'Recording stopped',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.bar,
            ),
          ),
          const SizedBox(width: 16),
          _Pressable(
            onTap: () => onChanged(!recording),
            builder: (context, hovered) => AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.onDeep.withValues(
                  alpha: hovered ? 0.24 : 0.16,
                ),
                borderRadius: const BorderRadius.all(Radius.circular(99)),
              ),
              child: Text(recording ? 'Stop' : 'Start', style: AppText.bar),
            ),
          ),
        ],
      ),
    );
  }
}
