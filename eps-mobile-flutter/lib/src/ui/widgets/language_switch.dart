import 'package:flutter/material.dart';

import '../../l10n/lang.dart';

/// The English / Filipino switch, the app's copy of the citizen web portal's LanguageSwitch: a pill with a
/// translate icon and EN | FIL, the chosen one filled. Made for a dark background (the welcome page).
class LanguageSwitch extends StatelessWidget {
  const LanguageSwitch({super.key});

  static const _labels = {'en': ('EN', 'English'), 'fil': ('FIL', 'Filipino')};

  @override
  Widget build(BuildContext context) {
    final lang = Lang.instance;
    return ListenableBuilder(
      listenable: lang,
      builder: (context, _) => Semantics(
        container: true,
        label: 'Language',
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
            color: Colors.white.withValues(alpha: 0.06),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 8, right: 6),
                child: Icon(
                  Icons.translate_rounded,
                  size: 16,
                  color: Colors.white.withValues(alpha: 0.7),
                ),
              ),
              for (final code in Lang.codes)
                _Option(
                  short: _labels[code]!.$1,
                  name: _labels[code]!.$2,
                  on: lang.code == code,
                  onTap: () => lang.set(code),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.short,
    required this.name,
    required this.on,
    required this.onTap,
  });

  final String short;
  final String name;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: on,
      label: name,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          constraints: const BoxConstraints(minWidth: 52, minHeight: 36),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: on ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(99),
          ),
          child: Text(
            short,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
              color: on ? const Color(0xFF14264F) : Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
