import 'package:go_router/go_router.dart';

import '../../features/posts/post_detail_screen.dart';
import '../../features/posts/new_post_screen.dart';
import '../../features/posts/add_exchange_screen.dart';
import '../../models/exchange_experience.dart';

import '../../features/auth/login_screen.dart';
import '../../features/auth/forgot_password_screen.dart';
import '../../features/home/add_university_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/home/university_detail_screen.dart';
import '../../features/matches/matches_screen.dart';
import '../../features/matches/student_profile_screen.dart';
import '../../models/student.dart';
import '../../features/places/add_place_screen.dart';
import '../../features/places/places_screen.dart';
import '../../features/profile/edit_profile_screen.dart';
import '../../features/profile/my_posts_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/auth/sign_up_account_screen.dart';
import '../../features/auth/sign_up_profile_screen.dart';
import '../../features/auth/verify_email_screen.dart';
import '../../shared/widgets/empty_view.dart';
import '../../shared/widgets/app_shell.dart';
import 'app_routes.dart';
import 'last_tab_keeper.dart';
import '../../providers/session_provider.dart';
import '../../shared/widgets/loading_view.dart';

import 'package:flutter/material.dart';

/// New instances isolate navigation stacks in tests and future app sessions.
const publicAppPaths = {
  AppRoutes.login,
  AppRoutes.forgotPassword,
  AppRoutes.signUpAccount,
  AppRoutes.signUpProfile,
  AppRoutes.verifyEmail,
  // Signup links here before the account has been created.
  AppRoutes.addUniversity,
};

const sessionLoadingPath = '/session-loading';

GoRouter createAppRouter({
  required SessionProvider session,
  String initialLocation = AppRoutes.login,
}) => GoRouter(
  initialLocation: initialLocation,
  refreshListenable: session,
  redirect: (context, state) {
    final path = state.uri.path;
    final isLoadingRoute = path == sessionLoadingPath;
    if (session.isLoading) {
      if (publicAppPaths.contains(path) || isLoadingRoute) return null;
      return Uri(
        path: sessionLoadingPath,
        queryParameters: {'from': state.uri.toString()},
      ).toString();
    }
    if (isLoadingRoute) {
      if (!session.isAuthenticated) return AppRoutes.login;
      final target = Uri.tryParse(state.uri.queryParameters['from'] ?? '/');
      if (target == null ||
          target.hasScheme ||
          target.hasAuthority ||
          !target.path.startsWith('/') ||
          target.path == sessionLoadingPath) {
        return AppRoutes.home;
      }
      return target.toString();
    }
    if (!session.isAuthenticated && !publicAppPaths.contains(path)) {
      return AppRoutes.login;
    }
    // A signed-in account that never verified its e-mail only gets the
    // Verify email screen, however it got here (sign-up, login, old session).
    final current = session.session;
    if (session.isAuthenticated &&
        current != null &&
        !current.emailVerified &&
        !publicAppPaths.contains(path)) {
      final email = current.email?.trim() ?? '';
      return Uri(
        path: AppRoutes.verifyEmail,
        queryParameters: {
          if (email.isNotEmpty) 'email': email,
          'notVerified': '1',
        },
      ).toString();
    }
    return null;
  },
  errorBuilder: (context, state) => Scaffold(
    body: SafeArea(
      child: EmptyView(
        icon: Icons.link_off,
        title: 'Page not found',
        message: 'This link is not available.',
        actionLabel: 'Go to Home',
        onAction: () => context.go(AppRoutes.home),
      ),
    ),
  ),
  routes: [
    GoRoute(
      path: sessionLoadingPath,
      builder: (context, state) => const Scaffold(
        body: SafeArea(child: LoadingView(message: 'Checking your session…')),
      ),
    ),
    GoRoute(
      path: AppRoutes.login,
      name: 'login',
      builder: (context, state) => const LoginScreen(),
    ),
    GoRoute(
      path: AppRoutes.forgotPassword,
      name: 'forgotPassword',
      builder: (context, state) => const ForgotPasswordScreen(),
    ),
    GoRoute(
      path: AppRoutes.signUpAccount,
      name: 'signUpAccount',
      builder: (context, state) => const SignUpAccountScreen(),
    ),
    GoRoute(
      path: AppRoutes.signUpProfile,
      name: 'signUpProfile',
      builder: (context, state) => const SignUpProfileScreen(),
    ),
    GoRoute(
      path: AppRoutes.verifyEmail,
      name: 'verifyEmail',
      builder: (context, state) => VerifyEmailScreen(
        email: state.uri.queryParameters['email'],
        sendFailed: state.uri.queryParameters['sendFailed'] == '1',
        notVerified: state.uri.queryParameters['notVerified'] == '1',
      ),
    ),
    GoRoute(
      path: AppRoutes.addUniversity,
      name: 'addUniversity',
      builder: (context, state) => AddUniversityScreen(
        forSignUp: state.uri.queryParameters['signUp'] == '1',
      ),
    ),
    // Forms and Post detail cover the shell, as in the PDF mockups.
    GoRoute(
      path: '/posts/new',
      name: 'newPost',
      builder: (context, state) => NewPostScreen(
        key: ValueKey(state.uri.toString()),
        universityId: state.uri.queryParameters['universityId'],
      ),
    ),
    // The New post form in edit mode; only the author gets the form.
    GoRoute(
      path: '/posts/:id/edit',
      name: 'editPost',
      builder: (context, state) => NewPostScreen(
        key: ValueKey('edit-${state.pathParameters['id']}'),
        editPostId: state.pathParameters['id'],
      ),
    ),
    GoRoute(
      path: '/posts/:id',
      name: 'postDetail',
      builder: (context, state) => PostDetailScreen(
        key: ValueKey(state.pathParameters['id']),
        postId: state.pathParameters['id']!,
      ),
    ),
    GoRoute(
      path: '/students/:id',
      name: 'studentProfile',
      builder: (context, state) => StudentProfileScreen(
        key: ValueKey(state.pathParameters['id']),
        studentId: state.pathParameters['id']!,
        student: state.extra is Student ? state.extra as Student : null,
      ),
    ),
    GoRoute(
      path: AppRoutes.addPlace,
      name: 'addPlace',
      builder: (context, state) => const AddPlaceScreen(),
    ),
    GoRoute(
      path: AppRoutes.editProfile,
      name: 'editProfile',
      builder: (context, state) => const EditProfileScreen(),
    ),
    GoRoute(
      path: AppRoutes.myPosts,
      name: 'myPosts',
      builder: (context, state) => const MyPostsScreen(),
    ),
    GoRoute(
      path: AppRoutes.addExchange,
      name: 'addExchange',
      builder: (context, state) => AddExchangeScreen(
        initialExperience: state.extra is ExchangeExperience
            ? state.extra as ExchangeExperience
            : null,
      ),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => LastTabKeeper(
        navigationShell: shell,
        // Only opening the app on Home continues on the saved tab; a link to
        // another page is left alone.
        restore: state.uri.path == AppRoutes.home,
        child: AppShell(navigationShell: shell),
      ),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.home,
              name: 'home',
              builder: (context, state) => const HomeScreen(),
              routes: [
                GoRoute(
                  path: 'universities/:id',
                  name: 'universityDetail',
                  builder: (context, state) => UniversityDetailScreen(
                    key: ValueKey(state.pathParameters['id']),
                    universityId: state.pathParameters['id']!,
                  ),
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.places,
              name: 'places',
              builder: (context, state) => const PlacesScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.matches,
              name: 'matches',
              builder: (context, state) => const MatchesScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.profile,
              name: 'profile',
              builder: (context, state) => const ProfileScreen(),
            ),
          ],
        ),
      ],
    ),
  ],
);
