import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_exception.dart';
import '../../services/google_identity.dart';
import '../../state/auth_controller.dart';
import '../../state/language_controller.dart';
import '../../theme/app_theme.dart';
import 'app_snack.dart';
import 'auth_scaffold.dart';
import 'eps_loader.dart';
import '../../l10n/lang.dart';

/// "or" between two ways of signing in, on the light sign-in pages.
class OrDivider extends StatelessWidget {
  const OrDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final line = Expanded(
      child: Container(height: 1, color: AppTheme.line),
    );
    return Row(
      children: [
        line,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            context.watch<LanguageController>().t('or'),
            style: const TextStyle(
              color: AppTheme.mute,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        line,
      ],
    );
  }
}

/// "Continue with Google": the Google account chooser, then the server. An existing account is
/// signed in ([onDone]); a new person goes on to complete their profile ([onGo]).
class GoogleButton extends StatefulWidget {
  const GoogleButton({super.key, required this.onGo, required this.onDone});

  final AuthGo onGo;
  final VoidCallback onDone;

  @override
  State<GoogleButton> createState() => _GoogleButtonState();
}

class _GoogleButtonState extends State<GoogleButton> {
  bool _busy = false;

  Future<void> _tap() async {
    setState(() => _busy = true);
    try {
      final outcome = await context.read<AuthController>().continueWithGoogle();
      if (!mounted || outcome == null) return; // backed out of the chooser
      final profile = outcome.profile;
      if (profile != null) {
        widget.onGo(
          AuthStep.completeProfile,
          email: profile.email,
          extra: profile,
        );
      } else {
        widget.onDone();
      }
    } on GoogleUnavailable catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } catch (_) {
      if (mounted) {
        showSnack(
          context,
          tr('Could not sign in with Google. Please try again.'),
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.watch<LanguageController>();
    return Semantics(
      button: true,
      label: l.t('google'),
      child: Material(
        color: Colors.white,
        shape: const StadiumBorder(side: BorderSide(color: AppTheme.field)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: _busy ? null : _tap,
          child: SizedBox(
            height: 54,
            child: Center(
              child: _busy
                  ? const DotsSpinner(color: Color(0xFF3C4043))
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Image.asset('assets/branding/google_g.png', width: 22),
                        const SizedBox(width: 12),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              l.t('google'),
                              maxLines: 1,
                              style: const TextStyle(
                                color: Color(0xFF3C4043),
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
