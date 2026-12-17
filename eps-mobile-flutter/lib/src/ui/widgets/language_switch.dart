import 'package:flutter/material.dart';

import '../../l10n/lang.dart';
import '../../theme/app_theme.dart';

/// The languages the app speaks, each named in English and in itself, with its flag.
const _choices = [
  (code: 'en', flag: '🇺🇸', name: 'English', own: 'Ingles'),
  (code: 'fil', flag: '🇵🇭', name: 'Filipino', own: 'Filipino'),
];

String _nameOf(String code) => _choices
    .firstWhere((c) => c.code == code, orElse: () => _choices.first)
    .name;

/// The welcome page's small language link: gold, underlined, under the Sign in button. Opens [showLanguageSheet].
class LanguageLink extends StatelessWidget {
  const LanguageLink({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Semantics(
        button: true,
        label: tr('Change language'),
        excludeSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => showLanguageSheet(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.translate_rounded,
                  size: 15,
                  color: AppTheme.secondary,
                ),
                const SizedBox(width: 6),
                Text(
                  '${tr('Language')}: ${_nameOf(Lang.instance.code)}',
                  style: const TextStyle(
                    color: AppTheme.secondary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    decoration: TextDecoration.underline,
                    decorationColor: AppTheme.secondary,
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

/// "Choose your language": a sheet that slides up with one card per language and a Continue button.
/// The choice applies (and is remembered) on Continue; closing the sheet keeps the current language.
Future<void> showLanguageSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => const _LanguageSheet(),
  );
}

class _LanguageSheet extends StatefulWidget {
  const _LanguageSheet();

  @override
  State<_LanguageSheet> createState() => _LanguageSheetState();
}

class _LanguageSheetState extends State<_LanguageSheet> {
  late String _picked = Lang.instance.code;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFD9DEE8),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 22),
          Text(
            tr('Choose your language'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppTheme.ink,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            tr('Select your preferred language to use ePS easily.'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppTheme.mute, height: 1.45),
          ),
          const SizedBox(height: 22),
          for (final c in _choices) ...[
            _Choice(
              flag: c.flag,
              label: c.name == c.own ? c.name : '${c.name} / ${c.own}',
              on: _picked == c.code,
              onTap: () => setState(() => _picked = c.code),
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 14),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(54),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            onPressed: () {
              Navigator.of(context).pop();
              Lang.instance.set(_picked);
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(tr('Continue')),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward_rounded, size: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.flag,
    required this.label,
    required this.on,
    required this.onTap,
  });

  final String flag;
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: on,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: BoxDecoration(
            color: on ? AppTheme.primary.withValues(alpha: 0.06) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: on ? AppTheme.primary : const Color(0xFFE3E7EF),
              width: on ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              Text(flag, style: const TextStyle(fontSize: 24)),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: AppTheme.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              on
                  ? const Icon(
                      Icons.check_circle_rounded,
                      color: AppTheme.primary,
                      size: 24,
                    )
                  : Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: const Color(0xFFC5CCD9), width: 1.6),
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The current language's name ("English", "Filipino"), for the My Account row.
String currentLanguageName() => _nameOf(Lang.instance.code);
