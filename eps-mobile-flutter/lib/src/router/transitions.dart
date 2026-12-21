import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../ui/screens/splash_screen.dart';

/// The splash zooms out softly and fades while the first page fades in over it (see [risePage]).
CustomTransitionPage<void> splashPage(GoRouterState s) {
  return CustomTransitionPage<void>(
    key: s.pageKey,
    child: const SplashScreen(),
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    transitionsBuilder: (context, animation, secondary, child) {
      final out = CurvedAnimation(parent: secondary, curve: Curves.easeInCubic);
      return FadeTransition(
        opacity: ReverseAnimation(out),
        child: ScaleTransition(
          scale: Tween(begin: 1.0, end: 1.08).animate(out),
          child: child,
        ),
      );
    },
  );
}

/// The first page after the splash (the welcome flow, or Home): it fades in and rises a little
/// while the splash fades out.
CustomTransitionPage<void> risePage(GoRouterState s, Widget child) {
  return CustomTransitionPage<void>(
    key: s.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 650),
    reverseTransitionDuration: const Duration(milliseconds: 250),
    transitionsBuilder: (context, animation, secondary, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 0.05),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}
