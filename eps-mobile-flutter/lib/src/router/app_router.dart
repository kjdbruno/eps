import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../l10n/lang.dart';
import '../state/auth_controller.dart';
import '../ui/widgets/feature_off.dart';
import '../ui/screens/account_forms_screen.dart';
import '../ui/screens/announcements_screen.dart';
import '../ui/screens/change_password_screen.dart';
import '../ui/screens/complaint_detail_screen.dart';
import '../ui/screens/discussion_list_screen.dart';
import '../ui/screens/discussion_thread_screen.dart';
import '../ui/screens/file_complaint_screen.dart';
import '../ui/screens/home_screen.dart';
import '../ui/screens/hotlines_screen.dart';
import '../ui/screens/my_complaints_screen.dart';
import '../ui/screens/onboarding_screen.dart';
import '../ui/screens/poll_list_screen.dart';
import '../ui/screens/poll_vote_screen.dart';
import '../ui/screens/profile_screen.dart';
import '../ui/screens/sos_history_screen.dart';
import '../ui/shell/home_shell.dart';
import 'transitions.dart';

class AppRouter {
  AppRouter(this._auth);
  final AuthController _auth;

  static final _rootKey = GlobalKey<NavigatorState>();
  static final _shellKey = GlobalKey<NavigatorState>();

  late final GoRouter router = GoRouter(
    navigatorKey: _rootKey,
    initialLocation: '/splash',
    refreshListenable: _auth,
    redirect: _redirect,
    routes: [
      GoRoute(path: '/splash', pageBuilder: (_, s) => splashPage(s)),
      // The welcome flow; `/?to=signin` opens it on its last page, the sign-in page (what Skip and every
      // "Sign in" button of the guest screens go to).
      GoRoute(
        path: '/',
        pageBuilder: (_, s) => risePage(
          s,
          OnboardingScreen(
            initialPage: s.uri.queryParameters['to'] == 'signin' ? 3 : 0,
          ),
        ),
      ),
      // The first login of an account that still has the temporary password it was emailed
      GoRoute(
        path: '/change-password',
        builder: (_, __) => const ChangePasswordScreen(),
      ),
      // Sign in is the last page of the welcome flow (`/?to=signin`). Create account, forgot password
      // and the verification codes are slide-up sheets over it (see ui/widgets/auth_sheet.dart).
      GoRoute(
        path: '/file-complaint',
        builder: (_, __) => FeatureGate(
          feature: 'feedback',
          name: tr('Feedback'),
          child: const FileComplaintScreen(),
        ),
      ),

      // Detail screens — top-level, so they cover the shell when pushed.
      GoRoute(
        path: '/discussions/:id',
        builder: (_, s) => FeatureGate(
          feature: 'discussion',
          name: tr('Discussions'),
          child: DiscussionThreadScreen(id: int.parse(s.pathParameters['id']!)),
        ),
      ),
      GoRoute(
        path: '/polls/:id',
        builder: (_, s) => FeatureGate(
          feature: 'survey',
          name: tr('Surveys'),
          child: PollVoteScreen(id: int.parse(s.pathParameters['id']!)),
        ),
      ),
      GoRoute(
        path: '/my-complaints/:id',
        builder: (_, s) =>
            ComplaintDetailScreen(id: int.parse(s.pathParameters['id']!)),
      ),

      // Guest-accessible list screens (also reachable, unshelled, when logged out)
      GoRoute(
        path: '/discussions',
        builder: (_, __) => FeatureGate(
          feature: 'discussion',
          name: tr('Discussions'),
          child: const DiscussionListScreen(),
        ),
      ),
      GoRoute(
        path: '/polls',
        builder: (_, __) => FeatureGate(
          feature: 'survey',
          name: tr('Surveys'),
          child: const PollListScreen(),
        ),
      ),

      // The numbers to call: for everyone, signed in or not.
      GoRoute(
        path: '/hotlines',
        builder: (_, __) => FeatureGate(
          feature: 'directory',
          name: tr('Directory'),
          child: const HotlinesScreen(),
        ),
      ),

      // The profile, over the shell; its path keeps it behind the sign-in like the tabs.
      GoRoute(path: '/home/profile', builder: (_, __) => const ProfileScreen()),
      GoRoute(path: '/home/sos', builder: (_, __) => const SosHistoryScreen()),
      GoRoute(
        path: '/home/edit-details',
        builder: (_, __) => const EditDetailsScreen(),
      ),
      GoRoute(
        path: '/home/password',
        builder: (_, __) => const NewPasswordScreen(),
      ),
      GoRoute(
        path: '/home/announcements',
        builder: (_, __) => FeatureGate(
          feature: 'announcement',
          name: tr('Announcements'),
          child: const AnnouncementsScreen(),
        ),
      ),

      // Authenticated area — bottom-nav shell.
      StatefulShellRoute.indexedStack(
        parentNavigatorKey: _rootKey,
        pageBuilder: (_, s, shell) => risePage(s, HomeShell(shell: shell)),
        branches: [
          StatefulShellBranch(
            navigatorKey: _shellKey,
            routes: [
              GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home/complaints',
                builder: (_, __) => const MyComplaintsScreen(),
              ),
            ],
          ),
          // the middle tab: the new feedback form as a page of its own
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home/file',
                builder: (_, __) => FeatureGate(
                  feature: 'feedback',
                  name: tr('Feedback'),
                  child: const FileComplaintScreen(page: true),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home/discussions',
                builder: (_, __) => FeatureGate(
                  feature: 'discussion',
                  name: tr('Discussions'),
                  child: const DiscussionListScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home/polls',
                builder: (_, __) => FeatureGate(
                  feature: 'survey',
                  name: tr('Surveys'),
                  child: const PollListScreen(),
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );

  String? _redirect(BuildContext context, GoRouterState state) {
    final loc = state.matchedLocation;

    // Still restoring the persisted session — hold on the splash.
    if (!_auth.isReady) return loc == '/splash' ? null : '/splash';

    // Session restored — leave the splash for the right landing spot.
    if (loc == '/splash') return _auth.isAuthenticated ? '/home' : '/';

    final authed = _auth.isAuthenticated;

    // Until they choose their own password the API refuses everything else, so nothing else is shown.
    final mustChange = authed && _auth.user!.mustChangePassword;
    if (mustChange)
      return loc == '/change-password' ? null : '/change-password';
    if (loc == '/change-password') return authed ? '/home' : '/';

    const authEntryPoints = {'/'};

    if (authed && authEntryPoints.contains(loc)) return '/home';

    final needsAuth = loc.startsWith('/home');
    if (!authed && needsAuth) return '/';

    return null;
  }
}
