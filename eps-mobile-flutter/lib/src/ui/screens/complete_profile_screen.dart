import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'package:provider/provider.dart';

import '../../api/api_exception.dart';
import '../../services/auth_service.dart';
import '../../state/auth_controller.dart';
import '../../state/language_controller.dart';
import '../widgets/app_snack.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/eps_loader.dart';
import '../widgets/pill_field.dart';
import '../widgets/privacy_consent.dart';

/// The last step for someone who continued with Google for the first time: Google gave a name and
/// a verified email; the City also needs a contact number to reach them about their feedback.
/// Nothing exists on the server until this is submitted.
class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({
    super.key,
    required this.scrollController,
    required this.profile,
    required this.onGo,
    required this.onDone,
  });

  final ScrollController scrollController;
  final GoogleProfile profile;
  final AuthGo onGo;

  /// The account is created and signed in: close the sheet and go on to the app.
  final VoidCallback onDone;

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _firstname = TextEditingController(text: widget.profile.firstname);
  late final _lastname = TextEditingController(text: widget.profile.lastname);
  final _phone = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _firstname.dispose();
    _lastname.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    // a Google sign-up creates the account here, so the policy is agreed to here
    if (!await PrivacyConsent.ensure(context) || !mounted) return;
    setState(() => _loading = true);
    try {
      await context.read<AuthController>().completeGoogleProfile(
            profile: widget.profile,
            firstname: _firstname.text.trim(),
            lastname: _lastname.text.trim(),
            phoneNo: _phone.text.trim(),
          );
      if (mounted) widget.onDone();
    } on ApiException catch (e) {
      if (!mounted) return;
      showSnack(context, e.message, error: true);
      // the 15 minutes ran out, or the account appeared meanwhile: start over with Google
      if (e.statusCode == 401 || e.statusCode == 409) {
        widget.onGo(AuthStep.login);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String? _required(String? v) => (v == null || v.trim().isEmpty)
      ? context.read<LanguageController>().t('required')
      : null;

  @override
  Widget build(BuildContext context) {
    final l = context.watch<LanguageController>();
    return AuthScaffold(
      scrollController: widget.scrollController,
      brand: true,
      title: l.t('cp_title'),
      subtitle: l.t('cp_sub'),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // the Google email, shown, not editable: it is what the account is tied to
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: AppTheme.line),
              ),
              child: Row(
                children: [
                  Image.asset('assets/branding/google_g.png', width: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.profile.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.verified_rounded,
                    size: 18,
                    color: AppTheme.primary,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            PillField(
              controller: _firstname,
              hint: l.t('first_name'),
              icon: Icons.person_outline_rounded,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.givenName],
              validator: _required,
            ),
            const SizedBox(height: 12),
            PillField(
              controller: _lastname,
              hint: l.t('last_name'),
              icon: Icons.person_outline_rounded,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.familyName],
              validator: _required,
            ),
            const SizedBox(height: 12),
            PillField(
              controller: _phone,
              hint: l.t('phone'),
              icon: Icons.phone_outlined,
              keyboardType: TextInputType.phone,
              autofillHints: const [AutofillHints.telephoneNumber],
              onSubmitted: (_) => _submit(),
              validator: (v) {
                if (_required(v) != null) return l.t('required');
                final ok = RegExp(r'^(09|\+639)\d{9}$').hasMatch(v!.trim());
                return ok ? null : l.t('phone_format');
              },
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                l.t('cp_why_phone'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.mute,
                  fontSize: 11.5,
                  height: 1.5,
                ),
              ),
            ),
            const SizedBox(height: 10),
            const PrivacyConsentRow(),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _loading ? null : _submit,
              child: _loading
                  ? const DotsSpinner(color: Color(0xFF1D1D1D))
                  : Text(l.t('cp_button')),
            ),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: () => widget.onGo(AuthStep.login),
                child: Text(l.t('cp_other')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
