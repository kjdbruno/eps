import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../api/api_exception.dart';
import '../../l10n/lang.dart';
import '../../state/auth_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/app_snack.dart';
import '../widgets/eps_loader.dart';
import '../widgets/eps_ui.dart';
import '../widgets/feed_page.dart' show HeaderWords, kListBackground;

/// A citizen changing their own name and contact number. The email is what they sign in with, so it
/// is shown but not changed here.
class EditDetailsScreen extends StatefulWidget {
  const EditDetailsScreen({super.key});

  @override
  State<EditDetailsScreen> createState() => _EditDetailsScreenState();
}

class _EditDetailsScreenState extends State<EditDetailsScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _first;
  late final TextEditingController _last;
  late final TextEditingController _phone;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthController>().user;
    _first = TextEditingController(text: user?.firstname ?? '');
    _last = TextEditingController(text: user?.lastname ?? '');
    _phone = TextEditingController(text: user?.phoneNo ?? '');
  }

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<String?> _save() async {
    if (!_form.currentState!.validate()) return '';
    await context.read<AuthController>().updateProfile(
          firstname: _first.text.trim(),
          lastname: _last.text.trim(),
          phoneNo: _phone.text.trim(),
        );
    return null;
  }

  String? _name(String? v) =>
      (v ?? '').trim().isEmpty ? tr('This is required.') : null;

  @override
  Widget build(BuildContext context) {
    final email = context.watch<AuthController>().user?.email;
    return _FormPage(
      title: tr('Edit my details'),
      subtitle: tr('Your name and contact number.'),
      button: tr('Save'),
      done: tr('Your details were saved.'),
      save: _save,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _first,
              maxLength: 60,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.givenName],
              decoration: InputDecoration(
                labelText: tr('First name'),
                counterText: '',
              ),
              validator: _name,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _last,
              maxLength: 60,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.familyName],
              decoration: InputDecoration(
                labelText: tr('Last name'),
                counterText: '',
              ),
              validator: _name,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(15),
              ],
              autofillHints: const [AutofillHints.telephoneNumber],
              decoration: InputDecoration(labelText: tr('Contact no.')),
              validator: (v) =>
                  (v ?? '').length < 10 ? tr('Enter 10 to 15 digits.') : null,
            ),
            if (email != null) ...[
              const SizedBox(height: 14),
              Text(
                tr(
                  'You sign in with {email}. It cannot be changed here.',
                  {'email': email},
                ),
                style: const TextStyle(fontSize: 12, color: AppTheme.mute),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A signed-in citizen choosing a new password. (The first sign-in with a temporary password has a
/// screen of its own, ChangePasswordScreen.)
class NewPasswordScreen extends StatefulWidget {
  const NewPasswordScreen({super.key});

  @override
  State<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends State<NewPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _hidden = true;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<String?> _save() async {
    if (!_form.currentState!.validate()) return '';
    await context
        .read<AuthController>()
        .changePassword(_current.text, _new.text);
    return null;
  }

  Widget _field(
    TextEditingController controller,
    String label,
    String? Function(String v) check, {
    bool eye = false,
  }) =>
      TextFormField(
        controller: controller,
        obscureText: _hidden,
        autofillHints: [
          controller == _current
              ? AutofillHints.password
              : AutofillHints.newPassword,
        ],
        decoration: InputDecoration(
          labelText: label,
          errorMaxLines: 3,
          suffixIcon: eye
              ? IconButton(
                  tooltip: tr('Show password'),
                  icon: Icon(
                    _hidden
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 20,
                    color: AppTheme.mute,
                  ),
                  onPressed: () => setState(() => _hidden = !_hidden),
                )
              : null,
        ),
        validator: (v) => check(v ?? ''),
      );

  @override
  Widget build(BuildContext context) {
    return _FormPage(
      title: tr('Change password'),
      subtitle: tr('Choose one that only you know.'),
      button: tr('Save my password'),
      done: tr('Your password was changed.'),
      save: _save,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _field(
              _current,
              tr('Current password'),
              (v) => v.isEmpty ? tr('Enter your password.') : null,
              eye: true,
            ),
            const SizedBox(height: 14),
            _field(
              _new,
              tr('New password'),
              (v) => v.length < 8
                  ? tr('The new password must be at least 8 characters.')
                  : null,
            ),
            const SizedBox(height: 14),
            _field(
              _confirm,
              tr('Confirm new password'),
              (v) =>
                  v != _new.text ? tr('The two passwords do not match.') : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// The blue header with its arrow back, a white card holding the fields, and the save button in a
/// footer that stays at the bottom (above the keyboard while typing).
class _FormPage extends StatefulWidget {
  const _FormPage({
    required this.title,
    required this.subtitle,
    required this.button,
    required this.done,
    required this.save,
    required this.child,
  });

  final String title;
  final String subtitle;
  final String button;

  /// Said when it worked.
  final String done;

  /// Saves; returns null when saved, or anything else when the form is not ready.
  final Future<String?> Function() save;
  final Widget child;

  @override
  State<_FormPage> createState() => _FormPageState();
}

class _FormPageState extends State<_FormPage> {
  bool _busy = false;
  String? _error;

  void _back() => context.canPop()
      ? context.pop()
      : GoRouter.of(context).go('/home/profile');

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      final problem = await widget.save();
      if (!mounted) return;
      if (problem == null) {
        snackOn(messenger, widget.done);
        _back();
        return;
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = tr('Something went wrong. Please try again.'));
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: kListBackground,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 20),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: AppTheme.heroGradient,
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          IconButton(
                            tooltip: tr('Back'),
                            color: Colors.white,
                            padding: EdgeInsets.zero,
                            alignment: Alignment.centerLeft,
                            icon: const Icon(Icons.arrow_back_rounded),
                            onPressed: _back,
                          ),
                          HeaderWords(widget.title, widget.subtitle),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: AppTheme.line),
                      ),
                      child: widget.child,
                    ),
                  ],
                ),
              ),
              DecoratedBox(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: AppTheme.line)),
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_error != null) ...[
                          ErrorBox(_error!),
                          const SizedBox(height: 10),
                        ],
                        FilledButton(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(54),
                            shape: const StadiumBorder(),
                          ),
                          onPressed: _busy ? null : _submit,
                          child: _busy
                              ? const DotsSpinner(color: Colors.white)
                              : Text(widget.button),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
