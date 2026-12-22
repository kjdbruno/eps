import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../api/api_exception.dart';
import '../../l10n/lang.dart';
import '../../models/complaint.dart';
import '../../models/user.dart';
import '../../services/complaint_service.dart';
import '../../services/google_identity.dart';
import '../../state/auth_controller.dart';
import '../../state/language_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/app_snack.dart';
import '../widgets/eps_loader.dart';
import '../widgets/eps_ui.dart';
import '../widgets/eps_prompt.dart';
import '../widgets/evidence_gallery.dart';
import '../widgets/feed_page.dart' show kListBackground;
import '../widgets/feedback_feed_card.dart';
import '../widgets/language_pill.dart';
import 'complaint_detail_screen.dart';

/// The citizen's own page: a blue card with their picture, three numbers about their feedback
/// and buttons to change their details or password; under it their details, the emergency
/// numbers and what they filed last. The gear holds the language,
/// help, logging out and closing the account.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const _side = 14.0;
  static const _latest = 3;

  late Future<List<Complaint>> _future;
  final _details = <int, Future<Complaint>>{};

  @override
  void initState() {
    super.initState();
    _future = context.read<ComplaintService>().myComplaints();
  }

  Future<void> _reload() async {
    if (!mounted) return;
    setState(() {
      _details.clear();
      _future = context.read<ComplaintService>().myComplaints();
    });
    await _future.catchError((_) => <Complaint>[]);
  }

  Future<Complaint> _detail(int id) => _details.putIfAbsent(
        id,
        () => context.read<ComplaintService>().detail(id),
      );

  Future<void> _open(Complaint c) async {
    await showComplaintSheet(context, c.id);
    _reload();
  }

  void _back() =>
      context.canPop() ? context.pop() : GoRouter.of(context).go('/home');

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthController>().user;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: kListBackground,
        body: SafeArea(
          bottom: false,
          child: EpsRefresh(
            onRefresh: _reload,
            child: FutureBuilder<List<Complaint>>(
              future: _future,
              builder: (context, snap) {
                final all = snap.data ?? const <Complaint>[];
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    _side,
                    8,
                    _side,
                    32 + MediaQuery.viewPaddingOf(context).bottom,
                  ),
                  children: [
                    _card(user, all, snap.hasData),
                    const SizedBox(height: 22),
                    _Heading(tr('Your details')),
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
                    const SizedBox(height: 14),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _NavTile(
                              icon: Icons.call_rounded,
                              color: AppTheme.primary,
                              title: tr('Directory'),
                              words: tr('Emergency hotlines'),
                              onTap: () => context.push('/hotlines'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _NavTile(
                              icon: Icons.sensors_rounded,
                              color: const Color(0xFFC41E3A),
                              title: tr('My SOS'),
                              words: tr('Alerts you sent'),
                              onTap: () => context.push('/home/sos'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    _Heading(tr('Latest feedback')),
                    ..._feed(snap, all),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// A button label that shrinks rather than wraps on a narrow phone.
  Widget _fitted(String text) =>
      FittedBox(fit: BoxFit.scaleDown, child: Text(text, maxLines: 1));

  Widget _card(AppUser? user, List<Complaint> all, bool loaded) {
    String n(Iterable<Complaint> of) => loaded ? '${of.length}' : '–';
    final open = all.where(
      (c) => c.status != 'completed' && c.status != 'cancelled',
    );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: AppTheme.heroGradient,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: AppTheme.deep.withValues(alpha: 0.22),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: CustomPaint(
        painter: const _WavePainter(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
          child: Column(
            children: [
              Row(
                children: [
                  _HeaderButton(
                    Icons.arrow_back_rounded,
                    tr('Back'),
                    _back,
                  ),
                  const Spacer(),
                  _HeaderButton(
                    Icons.settings_outlined,
                    tr('Settings'),
                    () => _openSettings(context),
                  ),
                ],
              ),
              _Avatar(user),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      user?.fullName ?? '',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.verified_rounded,
                    size: 20,
                    color: AppTheme.secondary,
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                tr('Citizen · City of San Fernando'),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.75),
                  fontSize: 12.5,
                ),
              ),
              const SizedBox(height: 30),
              Row(
                children: [
                  _Stat(n(all), tr('Filed')),
                  _Stat(n(open), tr('In progress')),
                  _Stat(
                    n(all.where((c) => c.status == 'completed')),
                    tr('Completed'),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppTheme.primary,
                        shape: const StadiumBorder(),
                        minimumSize: const Size.fromHeight(48),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        elevation: 0,
                      ),
                      onPressed: () => context.push('/home/edit-details'),
                      child: _fitted(tr('Edit my details')),
                    ),
                  ),
                  // a Google-only account has no password to change
                  if (user?.hasPassword ?? true) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(
                            color: Colors.white,
                            width: 1.5,
                          ),
                          shape: const StadiumBorder(),
                          minimumSize: const Size.fromHeight(48),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        onPressed: () => context.push('/home/password'),
                        child: _fitted(tr('Change password')),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _feed(
    AsyncSnapshot<List<Complaint>> snap,
    List<Complaint> all,
  ) {
    Widget note(String text) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 28),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppTheme.mute),
          ),
        );
    if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
      return const [
        Padding(padding: EdgeInsets.only(top: 24), child: EpsLoader()),
      ];
    }
    if (snap.hasError) return [note(tr('Could not load'))];
    if (all.isEmpty) return [note(tr('Nothing filed yet'))];
    final newest = [...all]..sort(
        (a, b) =>
            (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)),
      );
    return [
      for (final c in newest.take(_latest))
        Padding(
          key: ValueKey(c.id),
          padding: const EdgeInsets.only(bottom: 14),
          child: FeedbackFeedCard(
            complaint: c,
            detail: _detail(c.id),
            onTap: () => _open(c),
          ),
        ),
    ];
  }
}

/// One of the two big buttons under the details.
class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.words,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String words;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final round = BorderRadius.circular(22);
    return Material(
      color: Colors.white,
      borderRadius: round,
      child: InkWell(
        borderRadius: round,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: color.withValues(alpha: 0.12),
                child: Icon(icon, size: 22, color: color),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                words,
                style: const TextStyle(
                  fontSize: 11.5,
                  height: 1.35,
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

/// The language, help, logging out and closing the account.
Future<void> _openSettings(BuildContext page) {
  return showModalBottomSheet<void>(
    context: page,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: kListBackground,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (context) => SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        18,
        12,
        18,
        18 + MediaQuery.viewPaddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.field,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 14),
          _Heading(tr('Settings')),
          _Panel(
            children: [
              _Row(
                Icons.translate_rounded,
                tr('App language'),
                context.watch<LanguageController>().lang.label,
                onTap: () => showLanguagePicker(context),
              ),
              _Row(
                Icons.alternate_email_rounded,
                tr('Contact us'),
                'cicto@sanfernandocity.gov.ph',
              ),
            ],
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.secondary,
              foregroundColor: const Color(0xFF1D1D1D),
              minimumSize: const Size.fromHeight(52),
              elevation: 0,
            ),
            onPressed: () async {
              final auth = context.read<AuthController>();
              final router = GoRouter.of(page);
              Navigator.of(context).pop();
              await auth.logout();
              router.go('/');
            },
            icon: const Icon(Icons.logout_rounded, size: 20),
            label: Text(tr('Log out')),
          ),
          const SizedBox(height: 4),
          Center(
            child: TextButton(
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFC41E3A),
              ),
              onPressed: () => _confirmCloseAccount(context, page),
              child: Text(tr('Delete my account')),
            ),
          ),
          const Center(
            child: Text(
              'ePS · eParticipation System',
              style: TextStyle(fontSize: 11, color: AppTheme.mute),
            ),
          ),
        ],
      ),
    ),
  );
}

/// A slightly lighter band with a curved top, behind the numbers and buttons.
class _WavePainter extends CustomPainter {
  const _WavePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final top = size.height - 150;
    final path = Path()
      ..moveTo(0, top + 26)
      ..quadraticBezierTo(size.width * 0.5, top - 30, size.width, top + 26)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
        path, Paint()..color = Colors.white.withValues(alpha: 0.09));
  }

  @override
  bool shouldRepaint(_WavePainter old) => false;
}

class _HeaderButton extends StatelessWidget {
  const _HeaderButton(this.icon, this.label, this.onTap);

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: label,
        color: Colors.white,
        icon: Icon(icon),
        onPressed: onTap,
      );
}

/// The citizen's picture when the account has one, otherwise their initials, in a soft ring.
class _Avatar extends StatelessWidget {
  const _Avatar(this.user);

  final AppUser? user;

  @override
  Widget build(BuildContext context) {
    final picture = user?.avatar;
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: 0.22),
      ),
      child: CircleAvatar(
        radius: 48,
        backgroundColor: Colors.white,
        foregroundImage:
            picture == null || picture.isEmpty ? null : evidenceImage(picture),
        onForegroundImageError:
            picture == null || picture.isEmpty ? null : (_, __) {},
        child: Text(
          user?.initials ?? '?',
          style: const TextStyle(
            color: AppTheme.primary,
            fontSize: 30,
            fontWeight: FontWeight.w800,
          ),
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
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
              height: 1.15,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppTheme.ink,
          ),
        ),
      );
}

/// A rounded panel of rows with hairlines between them.
class _Panel extends StatelessWidget {
  const _Panel({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: AppTheme.line),
      ),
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
    return InkWell(onTap: onTap, child: row);
  }
}

/// "Delete my account" (required by the App Store for any app that lets people sign up). City policy
/// keeps every piece of feedback, so the server closes the account and clears its personal details
/// rather than erasing what was filed. The password is asked again so a phone left signed in can't
/// be used to close someone else's account.
Future<void> _confirmCloseAccount(
  BuildContext context,
  BuildContext page,
) async {
  final auth = context.read<AuthController>();
  final navigator = Navigator.of(context);
  final router = GoRouter.of(page);
  final messengerOfApp = ScaffoldMessenger.of(page);
  final closed = await showEpsPromptSheet<bool>(
    context,
    (_) => _CloseAccountSheet(auth: auth),
    dismissible: false,
  );
  if (closed != true) return;
  if (navigator.canPop()) navigator.pop();
  router.go('/');
  snackOn(messengerOfApp, tr('Your account has been deleted.'));
}

class _CloseAccountSheet extends StatefulWidget {
  const _CloseAccountSheet({required this.auth});

  final AuthController auth;

  @override
  State<_CloseAccountSheet> createState() => _CloseAccountSheetState();
}

class _CloseAccountSheetState extends State<_CloseAccountSheet> {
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
    // not swiped away or backed out of while the account is being closed
    return PopScope(
      canPop: !_busy,
      child: EpsPromptBody(
        icon: Icons.delete_outline_rounded,
        danger: true,
        title: tr('Delete your account?'),
        message: tr(
          'You will be signed out and will not be able to sign in again. '
          'Your name, email and contact number are removed from the account.\n\n'
          'Feedback you already filed stays with the City so the offices can finish '
          'acting on it, without your name on it.',
        ),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_withGoogle) ...[
              Text(
                tr('You signed up with Google, so you will confirm with the same Google account.'),
                textAlign: TextAlign.center,
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _error!,
                    textAlign: TextAlign.center,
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
          EpsPromptButton<bool>(
            EpsPromptAction(
              tr('Delete account'),
              true,
              primary: true,
              danger: true,
            ),
            label: _busy
                ? tr('Deleting…')
                : (_withGoogle
                    ? tr('Confirm with Google')
                    : tr('Delete account')),
            onPressed: _busy ? null : _submit,
          ),
          EpsPromptButton<bool>(
            EpsPromptAction(tr('Cancel'), false),
            onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          ),
        ],
      ),
    );
  }
}
