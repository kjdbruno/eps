import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Shown while [AuthController.bootstrap] restores the persisted session. The
/// router swaps it for `/home` or `/` as soon as `isReady` flips.
///
/// This is the Flutter-side splash. It plays once, in about 2.4 seconds:
///  1. a soft blue sky fades in and the ePS "e" scales in, while the two words of the name slide in
///     from the left and the right and meet under it;
///  2. a white circle grows from the middle and wipes the blue away;
///  3. the gold ring starts to circle the "e" (see [EpsLoader]) and keeps going until the router
///     leaves the splash.
///
/// The OS-level launch screen (visible before the engine starts) is configured via
/// `flutter_native_splash` — see `pubspec.yaml` and run `dart run flutter_native_splash:create`.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// Eases [t] from [from] to [to] into 0 - 1.
  static double _p(
    double t,
    double from,
    double to, [
    Curve curve = Curves.easeOutCubic,
  ]) =>
      curve.transform(((t - from) / (to - from)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    const size = 84.0;
    final title = Theme.of(context).textTheme.titleLarge?.copyWith(
          fontSize: 21,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        );
    return Scaffold(
      backgroundColor: Colors.white,
      body: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          final sky = _p(t, 0, 0.1);
          final logo = _p(t, 0, 0.26, Curves.easeOutBack);
          final logoFade = _p(t, 0, 0.18);
          final words = _p(t, 0.1, 0.38);
          final wipe = _p(t, 0.52, 0.8, Curves.easeInOutCubic);
          return Stack(
            fit: StackFit.expand,
            children: [
              // the blue sky, then the white circle that wipes it away
              Opacity(
                opacity: sky,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFFE3ECFA), Color(0xFFB9CFF0)],
                    ),
                  ),
                ),
              ),
              CustomPaint(painter: _WipePainter(wipe)),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Opacity(
                      opacity: logoFade,
                      child: Transform.scale(
                        scale: 0.55 + 0.45 * logo,
                        child: Image.asset(
                          'assets/branding/eps_e.png',
                          width: size,
                          filterQuality: FilterQuality.medium,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Opacity(
                      opacity: words,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Transform.translate(
                              offset: Offset(-70 * (1 - words), 0),
                              child: Text(
                                'eParticipation',
                                style: title?.copyWith(color: AppTheme.ink),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Transform.translate(
                              offset: Offset(70 * (1 - words), 0),
                              child: Text(
                                'System',
                                style: title?.copyWith(color: AppTheme.primary),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// A white circle that grows from the middle of the screen until it covers all of it.
class _WipePainter extends CustomPainter {
  _WipePainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final reach =
        math.sqrt(size.width * size.width + size.height * size.height) / 2;
    canvas.drawCircle(
      size.center(Offset.zero),
      reach * progress * 1.02,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_WipePainter old) => old.progress != progress;
}
