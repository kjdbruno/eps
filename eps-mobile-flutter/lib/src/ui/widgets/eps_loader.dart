import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../l10n/lang.dart';

/// The page loader: the ePS "e" with a gold ring that keeps circling it. Once a round a soft glow lights up
/// the handshake and a few sparkles fly out, like the opening animation of the ePS logo.
class EpsLoader extends StatefulWidget {
  const EpsLoader({
    super.key,
    this.size = 64,
    this.caption,
    this.lively = 1,
  });

  /// The width of the e.
  final double size;

  /// An optional line under the e ("Loading feedback...").
  final String? caption;

  /// How much of the gold ring, glow and sparkles shows, 0 to 1. The splash screen fades them in.
  final double lively;

  @override
  State<EpsLoader> createState() => _EpsLoaderState();
}

class _EpsLoaderState extends State<EpsLoader>
    with SingleTickerProviderStateMixin {
  /// One round: the ring turns twice, the glow lights up once near the end.
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final box = s * 1.9;
    return Semantics(
      label: widget.caption ?? tr('Loading'),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: box,
              height: box,
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, _) => Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: Opacity(
                        opacity: widget.lively,
                        child: CustomPaint(
                          painter: _GlowPainter(_c.value, s, behind: true),
                        ),
                      ),
                    ),
                    Image.asset(
                      'assets/branding/eps_e.png',
                      width: s,
                      filterQuality: FilterQuality.medium,
                      gaplessPlayback: true,
                    ),
                    Positioned.fill(
                      child: Opacity(
                        opacity: widget.lively,
                        child: CustomPaint(
                          painter: _GlowPainter(_c.value, s, behind: false),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: Opacity(
                        opacity: widget.lively,
                        child: CustomPaint(painter: _RingPainter(_c.value, s)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (widget.caption != null) ...[
              const SizedBox(height: 2),
              Text(
                widget.caption!,
                style: const TextStyle(color: AppTheme.mute, fontSize: 13),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// How bright the glow is at [t] (0 - 1 through the round): it swells and fades around 80 % of the way.
double _glowAt(double t) {
  final p = ((t - 0.66) / 0.3).clamp(0.0, 1.0);
  return math.sin(p * math.pi) * math.sin(p * math.pi);
}

/// The gold arc that circles the e: a bright head and a tail that fades out.
class _RingPainter extends CustomPainter {
  _RingPainter(this.t, this.s);

  final double t;
  final double s;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = s * 0.63;
    const sweep = math.pi * 1.05;
    final rect = Rect.fromCircle(center: Offset.zero, radius: r);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(t * math.pi * 4 - math.pi / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(2.0, s * 0.045)
      ..shader = SweepGradient(
        startAngle: math.pi * 2 - sweep,
        endAngle: math.pi * 2,
        colors: [
          AppTheme.secondary.withValues(alpha: 0),
          AppTheme.secondary.withValues(alpha: 0.55),
          AppTheme.secondary,
        ],
        stops: const [0, 0.55, 1],
      ).createShader(rect);
    canvas.drawArc(rect, -sweep, sweep, false, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.t != t || old.s != s;
}

/// The soft light behind and over the handshake, and the sparkles that fly out of it.
class _GlowPainter extends CustomPainter {
  _GlowPainter(this.t, this.s, {required this.behind});

  final double t;
  final double s;

  /// true: the wide halo under the e; false: the sparkles and the bright spot over the hands.
  final bool behind;

  static const _sparks = 14;

  @override
  void paint(Canvas canvas, Size size) {
    final g = _glowAt(t);
    if (g <= 0) return;
    // the handshake sits a little above the middle of the e
    final c = size.center(Offset.zero) + Offset(0, -s * 0.2);
    if (behind) {
      final r = s * (0.55 + 0.45 * g);
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [
              AppTheme.secondary.withValues(alpha: 0.5 * g),
              AppTheme.secondary.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
      return;
    }
    // a bright spot over the handshake
    final spot = s * 0.26;
    canvas.drawCircle(
      c,
      spot,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: 0.55 * g),
            AppTheme.secondary.withValues(alpha: 0.18 * g),
            AppTheme.secondary.withValues(alpha: 0),
          ],
          stops: const [0, 0.55, 1],
        ).createShader(Rect.fromCircle(center: c, radius: spot)),
    );
    // sparkles: they fly outwards while the glow fades
    final p = ((t - 0.74) / 0.26).clamp(0.0, 1.0);
    if (p <= 0) return;
    final paint = Paint();
    for (var i = 0; i < _sparks; i++) {
      final a = i * (math.pi * 2 / _sparks) + (i.isEven ? 0.12 : -0.1);
      final far = s * (0.62 + (i % 3) * 0.09);
      final d = s * 0.45 + (far - s * 0.45) * Curves.easeOut.transform(p);
      final o = c + Offset(math.cos(a), math.sin(a)) * d;
      paint.color = (i % 4 == 0 ? Colors.white : AppTheme.secondary)
          .withValues(alpha: (1 - p) * 0.95);
      final radius = math.max(1.0, s * (i.isEven ? 0.014 : 0.02));
      canvas.drawCircle(o, radius * (1 - p * 0.5), paint);
    }
  }

  @override
  bool shouldRepaint(_GlowPainter old) =>
      old.t != t || old.s != s || old.behind != behind;
}

/// Three dots that rise in turn: the small spinner for buttons and pull-to-refresh.
class DotsSpinner extends StatefulWidget {
  const DotsSpinner({super.key, this.color = Colors.white, this.size = 6});

  final Color color;

  /// The diameter of one dot.
  final double size;

  @override
  State<DotsSpinner> createState() => _DotsSpinnerState();
}

class _DotsSpinnerState extends State<DotsSpinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.size;
    return SizedBox(
      height: d * 2.4,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) SizedBox(width: d * 0.8),
              _dot(i),
            ],
          ],
        ),
      ),
    );
  }

  Widget _dot(int i) {
    // each dot is a third of a cycle behind the one before it
    final wave = math.sin(((_c.value - i / 3) % 1) * math.pi * 2);
    final up = wave.clamp(0.0, 1.0);
    return Transform.translate(
      offset: Offset(0, -up * widget.size * 0.7),
      child: Opacity(
        opacity: 0.45 + 0.55 * up,
        child: Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: widget.color,
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }
}

/// Pull-to-refresh with the three-dot spinner: the dots drop in at the top while you pull and
/// keep going until [onRefresh] finishes.
class EpsRefresh extends StatefulWidget {
  const EpsRefresh({super.key, required this.onRefresh, required this.child});

  final Future<void> Function() onRefresh;
  final Widget child;

  @override
  State<EpsRefresh> createState() => _EpsRefreshState();
}

class _EpsRefreshState extends State<EpsRefresh> {
  RefreshIndicatorStatus? _status;

  bool get _active =>
      _status != null &&
      _status != RefreshIndicatorStatus.done &&
      _status != RefreshIndicatorStatus.canceled;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        RefreshIndicator.noSpinner(
          onRefresh: widget.onRefresh,
          onStatusChange: (s) {
            if (mounted) setState(() => _status = s);
          },
          child: widget.child,
        ),
        Positioned(
          top: 10,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Center(
              child: AnimatedSlide(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                offset: _active ? Offset.zero : const Offset(0, -1.6),
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 200),
                  opacity: _active ? 1 : 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: AppTheme.line),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.deep.withValues(alpha: 0.16),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const DotsSpinner(color: AppTheme.primary),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
