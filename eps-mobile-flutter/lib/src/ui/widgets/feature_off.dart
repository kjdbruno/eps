import 'package:flutter/material.dart';

import '../../l10n/lang.dart';

const _amber = Color(0xFFFFF6E0);
const _amberLine = Color(0xFFF3DC9B);
const _amberInk = Color(0xFF6B4E00);

/// "X is read-only right now": what a part of the app shows while the Superadmin has it switched off (Preference > Features in
/// the staff app). Everything can still be read; nothing new can be added. The server refuses the writes, and the buttons
/// are disabled where they are.
class FeatureBanner extends StatelessWidget {
  const FeatureBanner({super.key, required this.name, this.margin});

  /// Of the feature, already translated: "Discussions", "Surveys"...
  final String name;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: _amber,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _amberLine),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(Icons.lock_outline_rounded, size: 19, color: _amberInk),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('{name} is read-only right now', {'name': name}),
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: _amberInk,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  tr(
                    'You can still read everything, but nothing new can be added until it is switched on again.',
                  ),
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: _amberInk,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The small amber "Read-only" tag on a card of a part that is switched off.
class ReadOnlyBadge extends StatelessWidget {
  const ReadOnlyBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(7, 3, 9, 3),
      decoration: BoxDecoration(
        color: _amber,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: _amberLine),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.lock_outline_rounded, size: 12, color: _amberInk),
          const SizedBox(width: 4),
          Text(
            tr('Read-only'),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: _amberInk,
            ),
          ),
        ],
      ),
    );
  }
}

/// Where the box to write in would be, while its part is switched off: a locked bar that says so.
class LockedNote extends StatelessWidget {
  const LockedNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _amber,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _amberLine),
      ),
      child: Row(
        children: [
          const Icon(Icons.lock_outline_rounded, size: 20, color: _amberInk),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: _amberInk,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
