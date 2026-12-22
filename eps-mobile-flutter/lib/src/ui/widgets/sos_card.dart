import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/lang.dart';
import '../../state/sos_controller.dart';
import '../../theme/app_theme.dart';
import 'sos_sheet.dart';

const _red = Color(0xFFC41E3A);

/// Opens the SOS sheet. While an SOS is open it says so.
class SosPill extends StatelessWidget {
  const SosPill({super.key});

  @override
  Widget build(BuildContext context) {
    // switched off by the Superadmin: the button is not there (an SOS that is still open keeps it)
    if (!context.select<SosController, bool>((sos) => sos.visible)) {
      return const SizedBox.shrink();
    }
    final on = context.select<SosController, bool>((sos) => sos.active);
    final ink = on ? AppTheme.ink : _red;
    return Semantics(
      button: true,
      label: on ? tr('Your SOS is open') : tr('Send an SOS'),
      excludeSemantics: true,
      child: Material(
        color: on ? AppTheme.secondary : Colors.white,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => showSosSheet(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (on) ...[
                  Icon(Icons.sensors_rounded, size: 17, color: ink),
                  const SizedBox(width: 6),
                ],
                Text(
                  on ? tr('SOS on') : 'SOS',
                  style: TextStyle(
                    fontSize: 16,
                    letterSpacing: on ? 0 : 1.2,
                    fontWeight: FontWeight.w900,
                    color: ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The SOS as a red card of its own; the whole card opens the sheet.
class SosCard extends StatelessWidget {
  const SosCard({super.key});

  @override
  Widget build(BuildContext context) {
    if (!context.select<SosController, bool>((sos) => sos.visible)) {
      return const SizedBox.shrink();
    }
    final on = context.select<SosController, bool>((sos) => sos.active);
    final round = BorderRadius.circular(24);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: round,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFDC3350), Color(0xFF9C1230)],
        ),
        boxShadow: [
          BoxShadow(
            color: _red.withValues(alpha: 0.28),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: round,
          onTap: () => showSosSheet(context),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 16, 12, 16),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 23,
                  backgroundColor: Colors.white,
                  child: Icon(Icons.sensors_rounded, size: 26, color: _red),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        on ? tr('Your SOS is open') : tr('Send an SOS'),
                        style: const TextStyle(
                          fontSize: 14.5,
                          height: 1.25,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        tr('The dispatcher gets your live location.'),
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.3,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                const SosPill(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
