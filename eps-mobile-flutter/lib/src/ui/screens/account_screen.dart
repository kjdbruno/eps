import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../api/api_exception.dart';
import '../../services/google_identity.dart';
import '../../models/complaint.dart';
import '../../services/complaint_service.dart';
import '../../state/auth_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/app_snack.dart';
import '../widgets/detail_scaffold.dart';
import '../widgets/eps_ui.dart';
import 'file_complaint_screen.dart';
import '../../l10n/lang.dart';
import '../widgets/language_pill.dart';
import '../../state/language_controller.dart';

/// Opens the profile as a slide-up sheet, like every other module.
Future<void> showProfileSheet(BuildContext context) => showEpsSheet<void>(
      context,
      (controller) => ProfileSheet(
        scrollController: controller,
        // the page that opened the sheet stays mounted: what the sheet opens next hangs off it
        parentContext: context,
      ),
    );

/// The profile: a blue header with a gold-ringed avatar, a strip of three numbers about your
/// feedback, then your details, shortcuts and help as soft panels, ending in "Log out".
class ProfileSheet extends StatefulWidget {
  const ProfileSheet({
    super.key,
    required this.scrollController,
    required this.parentContext,
  });

  final ScrollController scrollController;
  final BuildContext parentContext;

  @override
  State<ProfileSheet> createState() => _ProfileSheetState();
}

class _ProfileSheetState extends State<ProfileSheet> {
  late Future<List<Complaint>> _future;

  static const _active = [
    'pending',
    'unassigned',
    'received',
    'ongoing',
  ];

  @override
  void initState() {
    super.initState();
    _future = context
        .read<ComplaintService>()
        .myComplaints()
        .catchError((_) => <Complaint>[]);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final user = auth.user;

    // a destination from inside the sheet: close it first, then go
    final router = GoRouter.of(context);
    void leaveTo(void Function() go) {
      Navigator.of(context).pop();
      go();
    }

    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.accent,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      clipBehavior: Clip.antiAlias,
      child: SheetFrame(
        child: Stack(
          children: [
            ListView(
              controller: widget.scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              children: [
                // ---- the header ----
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(22, 0, 22, 74),
                      decoration: const BoxDecoration(
                        gradient: AppTheme.heroGradient,
                        borderRadius: BorderRadius.vertical(
                          bottom: Radius.circular(36),
                        ),
                      ),
                      child: Column(
                        children: [
                          const SizedBox(height: 30),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              tr('PROFILE'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.6,
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 3,
                              ),
                            ),
                            child: CircleAvatar(
                              radius: 42,
                              backgroundColor: Colors.white,
                              child: Text(
                                user?.initials ?? '?',
                                style: const TextStyle(
                                  color: AppTheme.primary,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            user?.fullName ?? '',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              tr('CITIZEN'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // the three numbers, overlapping the header's lower edge
                    Positioned(
                      left: 20,
                      right: 20,
                      bottom: -44,
                      child: FutureBuilder<List<Complaint>>(
                        future: _future,
                        builder: (context, snap) {
                          final all = snap.data ?? const <Complaint>[];
                          final waiting =
                              snap.connectionState == ConnectionState.waiting;
                          String n(int v) => waiting ? '–' : '$v';
                          return Container(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(26),
                              border: Border.all(color: AppTheme.line),
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.deep.withValues(alpha: 0.12),
                                  blurRadius: 22,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                _Stat(n(all.length), tr('Filed')),
                                const _VDivider(),
                                _Stat(
                                  n(
                                    all
                                        .where(
                                          (c) => _active.contains(c.status),
                                        )
                                        .length,
                                  ),
                                  tr('In progress'),
                                ),
                                const _VDivider(),
                                _Stat(
                                  n(
                                    all
                                        .where((c) => c.status == 'completed')
                                        .length,
                                  ),
                                  tr('Completed'),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 62),

                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 36),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ---- shortcuts ----
                      _Group(tr('Shortcuts')),
                      Row(
                        children: [
                          _Tile(
                            Icons.rate_review_rounded,
                            tr('My feedback'),
                            () => leaveTo(() => router.go('/home/complaints')),
                          ),
                          const SizedBox(width: 12),
                          _Tile(
                            Icons.add_comment_rounded,
                            tr('File new'),
                            () => leaveTo(
                              () => showFileFeedbackSheet(widget.parentContext),
                            ),
                            gold: true,
                          ),
                        ],
                      ),

                      // ---- details ----
                      _Group(tr('Your details')),
                      _Panel(
                        children: [
                          if (user?.email != null)
                            _Row(
                              Icons.mail_outline_rounded,
                              tr('Email'),
                              user!.email!,
                            ),
                          if (user?.phoneNo != null)
                            _Row(
                              Icons.phone_outlined,
                              tr('Contact no.'),
                              user!.phoneNo!,
                            ),
                        ],
                      ),

                      // ---- language ----
                      _Group(tr('Language')),
                      _Panel(
                        children: [
                          _Row(
                            Icons.translate_rounded,
                            tr('App language'),
                            context.watch<LanguageController>().lang.label,
                            onTap: () => showLanguagePicker(context),
                          ),
                        ],
                      ),

                      // ---- help ----
                      _Group(tr('Help')),
                      _Panel(
                        children: [
                          _Row(
                            Icons.alternate_email_rounded,
                            tr('Contact us'),
                            'cicto@sanfernandocity.gov.ph',
                          ),
                        ],
                      ),

                      // ---- log out ----
                      const SizedBox(height: 22),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.secondary,
                          foregroundColor: const Color(0xFF1D1D1D),
                          minimumSize: const Size.fromHeight(54),
                          elevation: 0,
                        ),
                        onPressed: () {
                          final auth = context.read<AuthController>();
                          Navigator.of(context).pop();
                          auth.logout();
                        },
                        icon: const Icon(Icons.logout_rounded, size: 20),
                        label: Text(tr('Log out')),
                      ),
                      const SizedBox(height: 6),
                      Center(
                        child: TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFFC41E3A),
                          ),
                          onPressed: () => _confirmCloseAccount(context),
                          child: Text(tr('Delete my account')),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Center(
                        child: Text(
                          'ePS · eParticipation System',
                          style: TextStyle(fontSize: 11, color: AppTheme.mute),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            // the grab handle and the close button float over the header
            Positioned(
              top: 10,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 4,
              right: 6,
              child: IconButton(
                color: Colors.white,
                tooltip: tr('Close'),
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label);

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: AppTheme.primary,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(fontSize: 11.5, color: AppTheme.mute),
          ),
        ],
      ),
    );
  }
}

class _VDivider extends StatelessWidget {
  const _VDivider();

  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 34, color: AppTheme.line);
}

class _Group extends StatelessWidget {
  const _Group(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 16,
            decoration: BoxDecoration(
              color: AppTheme.secondary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            text,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppTheme.ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// A square shortcut: an icon tile and its name.
class _Tile extends StatelessWidget {
  const _Tile(this.icon, this.label, this.onTap, {this.gold = false});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: gold ? AppTheme.secondary : Colors.white,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: gold ? AppTheme.secondary : AppTheme.line,
              ),
            ),
            child: Column(
              children: [
                Icon(
                  icon,
                  size: 26,
                  color: gold ? const Color(0xFF1D1D1D) : AppTheme.primary,
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: gold ? const Color(0xFF1D1D1D) : AppTheme.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A rounded panel of rows with hairlines between them.
class _Panel extends StatelessWidget {
  const _Panel({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 68, endIndent: 16),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.icon, this.title, this.subtitle, {this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;

  /// Makes the row a button, with a chevron at the end.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(
        children: [
          IconBox(icon, size: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: AppTheme.mute),
                ),
              ],
            ),
          ),
          if (onTap != null)
            const Icon(Icons.chevron_right_rounded, color: AppTheme.mute),
        ],
      ),
    );
    if (onTap == null) return row;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: row,
    );
  }
}

/// "Delete my account" (required by the App Store for any app that lets people sign up). City policy
/// keeps every piece of feedback, so the server closes the account and clears its personal details
/// rather than erasing what was filed. The password is asked again so a phone left signed in can't
/// be used to close someone else's account.
Future<void> _confirmCloseAccount(BuildContext context) async {
  final auth = context.read<AuthController>();
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  final closed = await showDialog<bool>(
    context: context,
    builder: (_) => _CloseAccountDialog(auth: auth),
  );
  if (closed != true) return;
  if (navigator.canPop()) navigator.pop();
  snackOn(messenger, tr('Your account has been deleted.'));
}

class _CloseAccountDialog extends StatefulWidget {
  const _CloseAccountDialog({required this.auth});

  final AuthController auth;

  @override
  State<_CloseAccountDialog> createState() => _CloseAccountDialogState();
}

class _CloseAccountDialogState extends State<_CloseAccountDialog> {
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  /// A Google-only account has no password: it confirms with Google instead.
  bool get _withGoogle {
    final u = widget.auth.user;
    return u != null && u.googleLinked && !u.hasPassword;
  }

  Future<void> _submit() async {
    if (!_withGoogle && _password.text.isEmpty) {
      setState(() => _error = tr('Enter your password.'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final done = _withGoogle
          ? await widget.auth.closeAccount(withGoogle: true)
          : await widget.auth.closeAccount(password: _password.text);
      if (!mounted) return;
      if (done) {
        Navigator.of(context).pop(true);
      } else {
        setState(() => _busy = false); // backed out of the Google chooser
      }
    } on GoogleUnavailable catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = tr('Something went wrong. Please try again.');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(tr('Delete your account?')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr('You will be signed out and will not be able to sign in again. '
                'Your name, email and contact number are removed from the account.\n\n'
                'Feedback you already filed stays with the City so the offices can finish '
                'acting on it, without your name on it.'),
          ),
          const SizedBox(height: 16),
          if (_withGoogle) ...[
            Text(
              tr('You signed up with Google, so you will confirm with the same Google account.'),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  style: const TextStyle(color: Color(0xFFC41E3A)),
                ),
              ),
          ] else
            TextField(
              controller: _password,
              obscureText: true,
              enabled: !_busy,
              autofillHints: const [AutofillHints.password],
              decoration: InputDecoration(
                labelText: tr('Your password'),
                errorText: _error,
              ),
              onSubmitted: (_) => _submit(),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: Text(tr('Cancel')),
        ),
        TextButton(
          style: TextButton.styleFrom(
            foregroundColor: const Color(0xFFC41E3A),
          ),
          onPressed: _busy ? null : _submit,
          child: Text(
            _busy
                ? tr('Deleting…')
                : (_withGoogle
                    ? tr('Confirm with Google')
                    : tr('Delete account')),
          ),
        ),
      ],
    );
  }
}
