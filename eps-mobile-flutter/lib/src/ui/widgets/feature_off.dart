import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/lang.dart';
import '../../state/features_controller.dart';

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

/// A page of a part of the app: the page itself, with the read-only banner on top while [feature] is switched off.
class FeatureGate extends StatelessWidget {
  const FeatureGate({
    super.key,
    required this.feature,
    required this.name,
    required this.child,
  });

  final String feature;
  final String name;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (context.watch<FeaturesController>().on(feature)) return child;
    return Material(
      color: Colors.white,
      child: Column(
        children: [
          SafeArea(
            bottom: false,
            child: FeatureBanner(
              name: name,
              margin: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            ),
          ),
          // the banner already covers the status bar
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

/// For the actions that open a sheet to add something: true while [feature] is on; otherwise a small message says it is
/// read-only and the answer is false.
Future<bool> ensureFeatureOn(
  BuildContext context,
  String feature,
  String name,
) async {
  if (context.read<FeaturesController>().on(feature)) return true;
  await showDialog<void>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(tr('{name} is read-only right now', {'name': name})),
      content: Text(
        tr(
          'You can still read everything, but nothing new can be added until it is switched on again.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog),
          child: Text(tr('OK')),
        ),
      ],
    ),
  );
  return false;
}
