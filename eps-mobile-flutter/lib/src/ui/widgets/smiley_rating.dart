import 'package:bootstrap_icons/bootstrap_icons.dart';
import 'package:flutter/material.dart';

import '../../l10n/lang.dart';
import '../../theme/app_theme.dart';

/// The five faces the staff app rates with, worst to best: a face, its filled form, its colour and
/// what it means.
const _faces = <(IconData, IconData, Color, String)>[
  (
    BootstrapIcons.emoji_angry,
    BootstrapIcons.emoji_angry_fill,
    Color(0xFFE53935),
    'Very dissatisfied',
  ),
  (
    BootstrapIcons.emoji_frown,
    BootstrapIcons.emoji_frown_fill,
    Color(0xFFF59E0B),
    'Dissatisfied',
  ),
  (
    BootstrapIcons.emoji_neutral,
    BootstrapIcons.emoji_neutral_fill,
    Color(0xFFE0B100),
    'Neutral',
  ),
  (
    BootstrapIcons.emoji_smile,
    BootstrapIcons.emoji_smile_fill,
    Color(0xFF7CB342),
    'Satisfied',
  ),
  (
    BootstrapIcons.emoji_laughing,
    BootstrapIcons.emoji_laughing_fill,
    Color(0xFF2E9E4F),
    'Very satisfied',
  ),
];

/// A 1 - 5 rating as a row of faces. [value] is 0 while nothing is chosen.
class SmileyRating extends StatelessWidget {
  const SmileyRating({super.key, required this.value, required this.onRate});

  final int value;
  final ValueChanged<int> onRate;

  @override
  Widget build(BuildContext context) {
    final chosen = value >= 1 && value <= 5 ? _faces[value - 1] : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                tr('How was this response?'),
                style: const TextStyle(fontSize: 12, color: AppTheme.body),
              ),
            ),
            if (chosen != null)
              Text(
                tr(chosen.$4),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: chosen.$3,
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (var i = 0; i < _faces.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(child: _face(i)),
            ],
          ],
        ),
      ],
    );
  }

  Widget _face(int i) {
    final (outline, filled, color, label) = _faces[i];
    final on = value == i + 1;
    return Semantics(
      button: true,
      selected: on,
      label: tr(label),
      child: Material(
        color: on ? color.withValues(alpha: 0.12) : const Color(0xFFF6F9FC),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: on ? color : AppTheme.line),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => onRate(i + 1),
          child: SizedBox(
            height: 44,
            child: Icon(
              on ? filled : outline,
              size: 22,
              color: on ? color : const Color(0xFF9AA7BA),
            ),
          ),
        ),
      ),
    );
  }
}
