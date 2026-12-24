import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import 'ajerni_logo.dart';

/// A branded loading indicator: the mark softly breathing inside a single
/// slow-pulsing glow, plus a thin indeterminate progress ring beneath it.
/// Deliberately restrained — one accent color, one easing curve — rather
/// than a multi-color spinner, so it reads as considered motion instead of
/// a generic widget demo.
class LogoLoader extends StatefulWidget {
  final double size;
  const LogoLoader({super.key, this.size = 72});

  @override
  State<LogoLoader> createState() => _LogoLoaderState();
}

class _LogoLoaderState extends State<LogoLoader> with TickerProviderStateMixin {
  late final AnimationController _breathe;
  late final AnimationController _ring;

  @override
  void initState() {
    super.initState();
    _breathe = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat(reverse: true);
    _ring = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
  }

  @override
  void dispose() {
    _breathe.dispose();
    _ring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return AjerniLogo(width: widget.size);
    return SizedBox(
      width: widget.size + 28,
      height: widget.size + 28,
      child: AnimatedBuilder(
        animation: Listenable.merge([_breathe, _ring]),
        builder: (context, child) {
          final t = Curves.easeInOut.transform(_breathe.value);
          final scale = 0.95 + (t * 0.05);
          final glow = 0.14 + (t * 0.16);
          return Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: Size.square(widget.size + 28),
                painter: _TrackPainter(sweep: _ring.value),
              ),
              Transform.scale(
                scale: scale,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    boxShadow: [
                      BoxShadow(color: AppColors.green.withValues(alpha: glow), blurRadius: 22, spreadRadius: -2),
                    ],
                  ),
                  child: AjerniLogo(width: widget.size),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// A faint full track with one short, slowly traveling brighter arc — the
/// restrained "something is happening" cue, not a loud spinner.
class _TrackPainter extends CustomPainter {
  final double sweep;
  _TrackPainter({required this.sweep});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(2);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = AppColors.border.withValues(alpha: 0.5);
    canvas.drawOval(rect, track);

    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = AppColors.rust.withValues(alpha: 0.85);
    const sweepAngle = 0.9;
    final start = sweep * 2 * 3.14159265 - sweepAngle / 2;
    canvas.drawArc(rect, start, sweepAngle, false, arc);
  }

  @override
  bool shouldRepaint(covariant _TrackPainter oldDelegate) => oldDelegate.sweep != sweep;
}

/// Drop-in full-space loading state: centers a [LogoLoader], optionally
/// with a caption, for a screen body that's waiting on data.
class LogoLoadingView extends StatelessWidget {
  final String? caption;
  const LogoLoadingView({super.key, this.caption});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const LogoLoader(),
          if (caption != null) ...[
            const SizedBox(height: 16),
            Text(caption!, style: Theme.of(context).textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}
