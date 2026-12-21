import 'package:flutter/material.dart';

import '../../l10n/lang.dart';
import '../../models/sos_alert.dart';

/// The signs a kind can be given in the staff app's Preference, drawn here with Material icons.
const _icons = <String, IconData>{
  'shield': Icons.local_police_rounded,
  'fire': Icons.local_fire_department_rounded,
  'medical': Icons.medical_services_rounded,
  'rescue': Icons.support_rounded,
  'car': Icons.directions_car_rounded,
  'water': Icons.water_rounded,
  'power': Icons.bolt_rounded,
  'child': Icons.child_care_rounded,
  'people': Icons.groups_rounded,
  'animal': Icons.pets_rounded,
  'alert': Icons.warning_rounded,
  'other': Icons.more_horiz_rounded,
};

IconData sosIcon(SosKind kind) => _icons[kind.icon] ?? Icons.more_horiz_rounded;

/// The pills: one at most, and none is fine. Pressing the chosen one again takes it back.
class SosKindPicker extends StatelessWidget {
  const SosKindPicker({
    super.key,
    required this.kinds,
    required this.value,
    required this.onChanged,
  });

  final List<SosKind> kinds;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    // all switched off: the SOS is sent without asking
    if (kinds.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        Text(
          tr('What kind of help do you need?'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: Color(0xFF16233A),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [for (final kind in kinds) _pill(kind)],
        ),
      ],
    );
  }

  Widget _pill(SosKind kind) {
    final on = value == kind.code;
    return Semantics(
      button: true,
      selected: on,
      label: tr(kind.label),
      excludeSemantics: true,
      child: Material(
        color: on ? kind.color : const Color(0xFFF1F5FB),
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => onChanged(on ? null : kind.code),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  sosIcon(kind),
                  size: 17,
                  color: on ? Colors.white : kind.color,
                ),
                const SizedBox(width: 6),
                Text(
                  tr(kind.label),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: on ? Colors.white : const Color(0xFF4C5C79),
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
