import 'package:flutter/material.dart';

import '../../l10n/lang.dart';
import '../../theme/app_theme.dart';

/// The bottom sheet every list filter is shown in: a title with Reset, the [groups] of choices,
/// and a button saying how many results there will be. Answers the new filter, or null when it
/// is closed without applying.
Future<F?> showFilterSheet<F>(
  BuildContext context, {
  required String title,
  required F current,
  required F cleared,
  required int Function(F filter) count,
  required List<Widget> Function(
    BuildContext context,
    F filter,
    ValueChanged<F> set,
  ) groups,
}) {
  var filter = current;
  return showModalBottomSheet<F>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => StatefulBuilder(
      builder: (context, setState) {
        void set(F next) => setState(() => filter = next);
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            10,
            20,
            20 + MediaQuery.viewPaddingOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.field,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.ink,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => set(cleared),
                    child: Text(tr('Reset')),
                  ),
                ],
              ),
              ...groups(context, filter, set),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(filter),
                  child: Text(
                    tr('Show results ({n})', {'n': '${count(filter)}'}),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

/// A titled set of choices in a filter sheet.
class FilterGroup extends StatelessWidget {
  const FilterGroup(this.title, this.choices, {super.key});

  final String title;
  final List<Widget> choices;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr(title).toUpperCase(),
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.9,
              color: AppTheme.mute,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: choices),
        ],
      ),
    );
  }
}

/// One pill in a [FilterGroup], filled when it is the one chosen.
class FilterChoice extends StatelessWidget {
  const FilterChoice(this.label, this.on, this.onTap, {super.key});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? AppTheme.primary : Colors.white,
        shape: StadiumBorder(
          side: BorderSide(color: on ? AppTheme.primary : AppTheme.line),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: on ? Colors.white : const Color(0xFF4C5C79),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
