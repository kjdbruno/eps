import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../l10n/lang.dart';
import '../../state/features_controller.dart';
import '../../theme/app_theme.dart';

/// "X is currently disabled": what a part of the app shows while the Superadmin has it switched off (Preference > Features in
/// the staff app). Nothing is hidden: the tab, the button and the page are all still there, and the page says this.
class FeatureOff extends StatelessWidget {
  const FeatureOff({super.key, required this.name});

  /// Of the feature, already translated: "Discussions", "Surveys"...
  final String name;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 420),
          padding: const EdgeInsets.fromLTRB(24, 30, 24, 26),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: AppTheme.line),
            boxShadow: [
              BoxShadow(
                color: AppTheme.deep.withValues(alpha: 0.12),
                blurRadius: 24,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircleAvatar(
                radius: 32,
                backgroundColor: Color(0xFFEAF1FC),
                child: Icon(
                  Icons.pause_circle_outline_rounded,
                  size: 34,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                tr('{name} is currently disabled', {'name': name}),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                tr('This part of the system is switched off for now. Please check back later.'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: AppTheme.mute,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A page of a part of the app: the page itself while [feature] is on, the "currently disabled" page while it is off.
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
    return Scaffold(
      backgroundColor: AppTheme.accent,
      body: SafeArea(
        child: Stack(
          children: [
            FeatureOff(name: name),
            if (context.canPop())
              Positioned(
                left: 8,
                top: 8,
                child: IconButton(
                  tooltip: tr('Back'),
                  onPressed: () => context.pop(),
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// For the actions that open a sheet or send something: true while [feature] is on; otherwise a small message says it is
/// disabled and the answer is false.
Future<bool> ensureFeatureOn(
  BuildContext context,
  String feature,
  String name,
) async {
  if (context.read<FeaturesController>().on(feature)) return true;
  await showDialog<void>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(tr('{name} is currently disabled', {'name': name})),
      content: Text(
        tr('This part of the system is switched off for now. Please check back later.'),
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
