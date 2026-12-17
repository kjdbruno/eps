import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// A soft light background: white to a pale blue, with a warm glow top right and a blue one
/// bottom left (the City's gold and blue, kept quiet). The welcome pages and the sign-in / sign-up pages share it.
class SoftBackdrop extends StatelessWidget {
  const SoftBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, Color(0xFFEFF4FB)],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -110,
            top: -90,
            child: _glow(AppTheme.secondary.withValues(alpha: 0.22), 330),
          ),
          Positioned(
            left: -140,
            bottom: -120,
            child: _glow(AppTheme.primary.withValues(alpha: 0.14), 400),
          ),
        ],
      ),
    );
  }

  Widget _glow(Color c, double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [c, c.withValues(alpha: 0)]),
        ),
      );
}
