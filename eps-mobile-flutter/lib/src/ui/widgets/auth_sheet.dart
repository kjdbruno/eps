import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../services/auth_service.dart';
import '../screens/complete_profile_screen.dart';
import '../screens/forgot_password_screen.dart';
import '../screens/register_screen.dart';
import '../screens/verify_email_screen.dart';
import 'auth_scaffold.dart';
import 'detail_scaffold.dart';

/// Opens a guest step. Creating an account (with verify-your-code and complete-your-profile, its
/// next steps) is a full page with a back arrow; forgot password is a slide-up sheet. Signing up (or
/// verifying) closes it and goes on to the app. Signing in is NOT a step: it is the last page of the
/// welcome flow (`/?to=signin`), and "Sign in" inside a step closes it and goes there.
Future<void> showAuthSheet(
  BuildContext context, {
  AuthStep step = AuthStep.register,
  String email = '',
  Object? extra,
}) {
  if (step == AuthStep.forgot) {
    return showEpsSheet<void>(
      context,
      (controller) => _AuthFlow(
        scrollController: controller,
        step: step,
        email: email,
        extra: extra,
      ),
    );
  }
  return Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => _AuthPage(step: step, email: email, extra: extra),
    ),
  );
}

/// The create-account steps as a page of their own.
class _AuthPage extends StatefulWidget {
  const _AuthPage({required this.step, required this.email, this.extra});

  final AuthStep step;
  final String email;
  final Object? extra;

  @override
  State<_AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<_AuthPage> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AuthAsPage(
        onBack: () => Navigator.of(context).pop(),
        child: _AuthFlow(
          scrollController: _scroll,
          step: widget.step,
          email: widget.email,
          extra: widget.extra,
          asPage: true,
        ),
      ),
    );
  }
}

class _AuthFlow extends StatefulWidget {
  const _AuthFlow({
    required this.scrollController,
    required this.step,
    required this.email,
    this.extra,
    this.asPage = false,
  });

  final ScrollController scrollController;
  final AuthStep step;
  final String email;
  final Object? extra;
  final bool asPage;

  @override
  State<_AuthFlow> createState() => _AuthFlowState();
}

class _AuthFlowState extends State<_AuthFlow> {
  late AuthStep _step = widget.step;
  late String _email = widget.email;
  late Object? _extra = widget.extra;

  void _go(AuthStep step, {String email = '', Object? extra}) {
    if (step == AuthStep.login) {
      // back to the sign-in page underneath (or on to it, when this was opened from another screen)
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

  /// Signed in: close this, then into the app.
  void _done() {
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    router.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.scrollController;
    // one step at a time: the steps share one scroll controller, so no cross-fade
    final body = KeyedSubtree(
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
    );
    return widget.asPage ? body : SheetFrame(child: body);
  }
}
