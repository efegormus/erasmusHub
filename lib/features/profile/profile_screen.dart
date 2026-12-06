import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/router/app_routes.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../models/user_profile.dart';
import '../../providers/profile_provider.dart';
import '../../services/repositories/auth_repository.dart';
import '../../shared/widgets/empty_view.dart';
import '../../shared/widgets/error_view.dart';
import '../../shared/widgets/loading_view.dart';
import '../../shared/widgets/user_avatar.dart';
import '../auth/auth_error_messages.dart';
import 'widgets/experience_card.dart';
import 'widgets/theme_switch.dart';

/// Profile (view mode): details, experiences and contact links.
/// Reads the signed-in user's profile from [ProfileProvider].
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProfileProvider>();
    final profile = provider.profile;
    final Widget body;
    if (profile != null) {
      body = _ProfileContent(profile: profile);
    } else if (provider.error != null) {
      body = _StateWithLogOut(
        child: ErrorView(
          title: 'Could not load your profile',
          message: authErrorMessage(provider.error!),
          onRetry: provider.retry,
        ),
      );
    } else if (provider.isLoading) {
      body = const _StateWithLogOut(
        child: LoadingView(message: 'Loading your profile…'),
      );
    } else {
      body = const _StateWithLogOut(
        child: EmptyView(
          icon: Icons.person_off_outlined,
          title: 'Profile not found',
          message: 'We could not find your profile details.',
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: SafeArea(child: body),
    );
  }
}

/// Loading, empty and error states keep the Log out button reachable.
class _StateWithLogOut extends StatelessWidget {
  const _StateWithLogOut({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(child: child),
        const ThemeSwitch(),
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: TextButton(
            onPressed: () => _logOut(context),
            child: const Text('Log out'),
          ),
        ),
      ],
    );
  }
}

class _ProfileContent extends StatelessWidget {
  const _ProfileContent({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    String shown(String value) => value.isEmpty ? 'Not added' : value;
    final contacts = <String>[
      'Instagram: ${shown(profile.instagram)}',
      'LinkedIn: ${shown(profile.linkedin)}',
      'Phone: ${shown(profile.phone)}',
    ];
    return Align(
      alignment: Alignment.topCenter,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  UserAvatar(name: profile.name, radius: 32),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(profile.name, style: AppTextStyles.title),
                        const SizedBox(height: AppSpacing.xs),
                        Chip(label: Text(profile.status.label)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              _InfoRow(label: 'Home university', value: profile.homeUniversity),
              const SizedBox(height: AppSpacing.md),
              _InfoRow(
                label: 'Major · Double major / minor',
                value: profile.minor.isEmpty
                    ? profile.major
                    : '${profile.major} · ${profile.minor}',
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Erasmus+/Exchange Experiences', style: AppTextStyles.title),
              const SizedBox(height: AppSpacing.sm),
              if (profile.experiences.isEmpty)
                Text(
                  'No experiences yet.',
                  style: AppTextStyles.body.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                )
              else
                for (final experience in profile.experiences)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: ExperienceCard(experience: experience),
                  ),
              const SizedBox(height: AppSpacing.md),
              Text('Contact links', style: AppTextStyles.title),
              const SizedBox(height: AppSpacing.sm),
              for (final line in contacts)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Text(line, style: AppTextStyles.body),
                ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                onPressed: () => context.push(AppRoutes.editProfile),
                child: const Text('Edit profile'),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextButton(
                onPressed: () => context.push(AppRoutes.myPosts),
                child: const Text('My posts'),
              ),
              const ThemeSwitch(),
              TextButton(
                onPressed: () => _logOut(context),
                child: const Text('Log out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _logOut(BuildContext context) async {
  final auth = context.read<AuthRepository>();
  final messenger = ScaffoldMessenger.of(context);
  final router = GoRouter.of(context);
  try {
    await auth.signOut();
  } catch (error) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(authErrorMessage(error))));
    return;
  }
  router.go(AppRoutes.login);
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyles.label.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(value, style: AppTextStyles.body),
      ],
    );
  }
}
