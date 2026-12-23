import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_exception.dart';
import '../../services/auth_service.dart';
import '../../state/auth_controller.dart';
import '../widgets/app_snack.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/eps_ui.dart';
import '../widgets/otp_field.dart';
import '../widgets/eps_loader.dart';
import '../../l10n/lang.dart';

class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({
    super.key,
    required this.email,
    required this.scrollController,
    required this.onDone,
    this.sent,
  });

  final String email;

  /// Where the code went; null when this step was reached from signing in.
  final CodeSent? sent;
  final ScrollController scrollController;

  /// Verified (and so signed in): close the sheet and go on to the app.
  final VoidCallback onDone;

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  final _otpKey = GlobalKey<OtpFieldState>();
  bool _loading = false;
  String? _error;
  late CodeSent? _sent = widget.sent;

  String get _subtitle {
    final email = widget.email.isEmpty ? tr('your email') : widget.email;
    return switch (_sent?.channel) {
      'sms' => tr(
          'Enter the 6-digit code we texted to {phone}.',
          {'phone': _sent!.sentTo},
        ),
      'email' =>
        tr('Enter the 6-digit code sent to {email}.', {'email': email}),
      _ => tr(
          'Enter the 6-digit code we sent by text to your mobile number, or to {email}.',
          {'email': email},
        ),
    };
  }

  Future<void> _submit() async {
    final code = _otpKey.currentState?.value ?? '';
    if (code.length != 6) {
      setState(() => _error = tr('Enter the full 6-digit code.'));
      return;
    }
    if (widget.email.isEmpty) {
      setState(
        () => _error = tr('Email is missing — sign in or register again.'),
      );
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await context.read<AuthController>().verifyEmail(widget.email, code);
      if (mounted) widget.onDone();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resend({bool byEmail = false}) async {
    try {
      final sent = await context
          .read<AuthController>()
          .resendVerification(widget.email, byEmail: byEmail);
      if (!mounted) return;
      setState(() => _sent = sent);
      showSnack(
        context,
        tr(
          sent.channel == 'sms'
              ? 'A new code has been sent by text message.'
              : 'A new code has been sent to your email.',
        ),
      );
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      scrollController: widget.scrollController,
      title: tr('Verify Account'),
      icon: Icons.verified_user_outlined,
      subtitle: _subtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OtpField(key: _otpKey, onCompleted: (_) => _submit()),
          if (_error != null) ...[
            const SizedBox(height: 12),
            ErrorBox(_error!),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _loading ? null : _submit,
            child: _loading
                ? const DotsSpinner(color: Colors.white)
                : Text(tr('Verify')),
          ),
          TextButton(
            onPressed: () => _resend(),
            child: Text(tr('Resend code')),
          ),
          if (_sent?.channel != 'email')
            TextButton(
              onPressed: () => _resend(byEmail: true),
              child: Text(tr('Send the code to my email instead')),
            ),
        ],
      ),
    );
  }
}
