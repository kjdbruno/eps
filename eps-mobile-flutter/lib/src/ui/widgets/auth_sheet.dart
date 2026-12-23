import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../services/auth_service.dart';
import '../screens/complete_profile_screen.dart';
import '../screens/forgot_password_screen.dart';
import '../screens/register_screen.dart';
import '../screens/verify_email_screen.dart';
import 'auth_scaffold.dart';
import 'detail_scaffold.dart';

/// Opens the guest sheet: create account, forgot password, verify-your-email and complete-your-profile
/// are steps of one slide-up modal, so moving between them never leaves the page underneath. Signing
/// up (or verifying the email) closes it and goes on to the app. Signing in is NOT a step: it is the
/// last page of the welcome flow (`/?to=signin`), and "Sign in" inside the sheet closes it and goes there.
Future<void> showAuthSheet(
  BuildContext context, {
  AuthStep step = AuthStep.register,
  String email = '',
  Object? extra,
}) =>
    showEpsSheet<void>(
      context,
      (controller) => _AuthSheet(
        scrollController: controller,
        step: step,
        email: email,
        extra: extra,
      ),
    );

class _AuthSheet extends StatefulWidget {
  const _AuthSheet({
    required this.scrollController,
    required this.step,
    required this.email,
    this.extra,
  });

  final ScrollController scrollController;
  final AuthStep step;
  final String email;
  final Object? extra;

  @override
  State<_AuthSheet> createState() => _AuthSheetState();
}

class _AuthSheetState extends State<_AuthSheet> {
  late AuthStep _step = widget.step;
  late String _email = widget.email;
  late Object? _extra = widget.extra;

  void _go(AuthStep step, {String email = '', Object? extra}) {
    if (step == AuthStep.login) {
      // back to the sign-in page underneath (or on to it, when the sheet was opened from another screen)
      final router = GoRouter.of(context);
      Navigator.of(context).pop();
      router.go('/?to=signin');
      return;
    }
    setState(() {
      _step = step;
      _email = email;
      _extra = extra;
    });
    // a new step starts at the top
    if (widget.scrollController.hasClients) widget.scrollController.jumpTo(0);
  }

  /// Signed in: close the sheet, then into the app.
  void _done() {
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    router.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.scrollController;
    return SheetFrame(
      // one step at a time: the steps share the sheet's scroll controller, so no cross-fade
      child: KeyedSubtree(
        key: ValueKey(_step),
        child: switch (_step) {
          // never shown: _go sends "sign in" to the sign-in page
          AuthStep.login => const SizedBox.shrink(),
          AuthStep.register =>
            RegisterScreen(scrollController: c, onGo: _go, onDone: _done),
          AuthStep.forgot => ForgotPasswordScreen(
              scrollController: c,
              onGo: _go,
              email: _email,
            ),
          AuthStep.completeProfile => CompleteProfileScreen(
              scrollController: c,
              profile: _extra as GoogleProfile,
              onGo: _go,
              onDone: _done,
            ),
          AuthStep.verifyEmail => VerifyEmailScreen(
              scrollController: c,
              email: _email,
              sent: _extra is CodeSent ? _extra as CodeSent : null,
              onDone: _done,
            ),
        },
      ),
    );
  }
}
