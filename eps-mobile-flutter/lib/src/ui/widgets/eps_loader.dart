import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../l10n/lang.dart';

/// The loader for a page or a part of one: a white disc with three dots that breathe.
class EpsLoader extends StatelessWidget {
  const EpsLoader({super.key, this.size = 48, this.caption});

  /// The diameter of the disc.
  final double size;

  /// What is loading ("Loading feedback..."). Read out by screen readers, not shown.
  final String? caption;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: caption ?? tr('Loading'),
      child: Center(child: LoaderDisc(size: size)),
    );
  }
}

/// The white disc with its thin ring and soft shadow, holding the dots.
class LoaderDisc extends StatelessWidget {
  const LoaderDisc({super.key, this.size = 48});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: AppTheme.primary.withValues(alpha: 0.22)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.deep.withValues(alpha: 0.10),
            blurRadius: 16,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: DotsSpinner(color: AppTheme.primary, size: size * 0.11),
    );
  }
}

/// Three dots that breathe: close together with the middle one big, then apart with the outer two
/// big. On its own inside buttons, and in a [LoaderDisc] everywhere else.
class DotsSpinner extends StatefulWidget {
  const DotsSpinner({super.key, this.color = Colors.white, this.size = 6});

  final Color color;

  /// The diameter of a dot at its biggest.
  final double size;

  @override
  State<DotsSpinner> createState() => _DotsSpinnerState();
}

class _DotsSpinnerState extends State<DotsSpinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1330),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.size;
    return CustomPaint(
      size: Size(d * 4.6, d * 2.4),
      painter: _DotsPainter(_c, widget.color, d),
    );
  }
}

class _DotsPainter extends CustomPainter {
  _DotsPainter(this.t, this.color, this.d) : super(repaint: t);

  final Animation<double> t;
  final Color color;
  final double d;

  @override
  void paint(Canvas canvas, Size size) {
    // 0 is close together, 1 is apart; it lingers a little at both ends
    final open = Curves.easeInOut.transform(
      0.5 - 0.5 * math.cos(t.value * math.pi * 2),
    );
    final centre = size.center(Offset.zero);
    final apart = d * (1.3 + 0.5 * open);
    final middle = d / 2 * (1 - 0.34 * open);
    final outer = d / 2 * (0.66 + 0.34 * open);
    final paint = Paint()..color = color;
    canvas.drawCircle(centre, middle, paint);
    canvas.drawCircle(centre.translate(-apart, 0), outer, paint);
    canvas.drawCircle(centre.translate(apart, 0), outer, paint);
  }

  @override
  bool shouldRepaint(_DotsPainter old) => old.color != color || old.d != d;
}

/// Pull-to-refresh with the loader: its disc drops in at the top while you pull and keeps going
/// until [onRefresh] finishes.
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
                  child: const LoaderDisc(),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
