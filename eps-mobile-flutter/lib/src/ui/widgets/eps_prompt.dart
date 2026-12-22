import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

const _red = Color(0xFFC41E3A);

/// One button of a prompt: the value it answers with, and how it looks.
class EpsPromptAction<T> {
  const EpsPromptAction(
    this.label,
    this.value, {
    this.primary = false,
    this.danger = false,
  });

  final String label;
  final T? value;

  /// The filled button (the others are plain).
  final bool primary;

  /// Red: it deletes or cancels something.
  final bool danger;
}

/// Opens [builder] as a small sheet that slides up from the bottom, above the keyboard. Every question and notice in the app uses
/// this instead of a dialog in the middle of the screen.
Future<T?> showEpsPromptSheet<T>(
  BuildContext context,
  WidgetBuilder builder, {
  bool dismissible = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: dismissible,
    enableDrag: dismissible,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheet) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheet).bottom),
      child: builder(sheet),
    ),
  );
}

/// A question or a notice as a slide-up sheet: the answer is the [EpsPromptAction.value] of the button pressed (null when it is
/// swiped away or the button has no value).
Future<T?> showEpsPrompt<T>(
  BuildContext context, {
  required String title,
  String? message,
  Widget? content,
  required List<EpsPromptAction<T>> actions,
  IconData icon = Icons.help_outline_rounded,
  bool danger = false,
}) {
  return showEpsPromptSheet<T>(
    context,
    (sheet) => EpsPromptBody(
      title: title,
      message: message,
      content: content,
      icon: icon,
      danger: danger,
      actions: [
        for (final a in actions)
          EpsPromptButton(a, onPressed: () => Navigator.of(sheet).pop(a.value)),
      ],
    ),
  );
}

/// What sits inside the sheet: the handle, a round icon, the title, the words, and the buttons stacked full width.
class EpsPromptBody extends StatelessWidget {
  const EpsPromptBody({
    super.key,
    required this.title,
    this.message,
    this.content,
    required this.actions,
    this.icon = Icons.help_outline_rounded,
    this.danger = false,
  });

  final String title;
  final String? message;
  final Widget? content;
  final List<Widget> actions;
  final IconData icon;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final ink = danger ? _red : AppTheme.primary;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 10, 22, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.line,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Center(
              child: CircleAvatar(
                radius: 28,
                backgroundColor: ink.withValues(alpha: 0.1),
                child: Icon(icon, size: 30, color: ink),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: AppTheme.ink,
              ),
            ),
            if (message != null) ...[
              const SizedBox(height: 8),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  color: AppTheme.body,
                ),
              ),
            ],
            if (content != null) ...[const SizedBox(height: 14), content!],
            const SizedBox(height: 20),
            for (var i = 0; i < actions.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              actions[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// A prompt button: filled when it is the main one (red when it deletes or cancels), plain otherwise.
class EpsPromptButton<T> extends StatelessWidget {
  const EpsPromptButton(
    this.action, {
    super.key,
    required this.onPressed,
    this.label,
  });

  final EpsPromptAction<T> action;
  final VoidCallback? onPressed;

  /// Replaces the action's own label (a button that says "Deleting…" while it works).
  final String? label;

  @override
  Widget build(BuildContext context) {
    final text = Text(label ?? action.label);
    if (action.primary) {
      return FilledButton(
        style: action.danger
            ? FilledButton.styleFrom(backgroundColor: _red)
            : null,
        onPressed: onPressed,
        child: text,
      );
    }
    return TextButton(
      style: action.danger ? TextButton.styleFrom(foregroundColor: _red) : null,
      onPressed: onPressed,
      child: text,
    );
  }
}
