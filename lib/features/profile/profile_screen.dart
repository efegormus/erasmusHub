import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/router/app_routes.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/link_utils.dart';
import '../../models/user_profile.dart';
import '../../providers/profile_provider.dart';
import '../../services/link_launcher.dart';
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
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: _ContactLink(
                  label: 'Instagram',
                  value: instagramUri(profile.instagram) == null
                      ? profile.instagram.trim()
                      : '@${instagramHandle(profile.instagram)}',
                  uri: instagramUri(profile.instagram),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: _ContactLink(
                  label: 'LinkedIn',
                  value: linkedinUri(profile.linkedin) == null
                      ? profile.linkedin.trim()
                      : _linkedinShown(profile.linkedin),
                  uri: linkedinUri(profile.linkedin),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: _PhoneLine(value: profile.phone),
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

/// A contact row: a tappable link when the saved text is a valid address
/// ([uri] is not null), plain text otherwise, so a typo never opens something
/// unexpected.
class _ContactLink extends StatelessWidget {
  const _ContactLink({
    required this.label,
    required this.value,
    required this.uri,
  });

  final String label;
  final String value;
  final Uri? uri;

  Future<void> _open(BuildContext context, Uri target) async {
    final messenger = ScaffoldMessenger.of(context);
    final launcher = context.read<LinkLauncher>();
    var opened = false;
    try {
      opened = await launcher.open(target);
    } catch (_) {
      opened = false;
    }
    if (!opened) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Could not open this link.')),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final target = uri;
    if (value.isEmpty || target == null) {
      return Text(
        '$label: ${value.isEmpty ? 'Not added' : value}',
        style: AppTextStyles.body,
      );
    }
    return Row(
      children: [
        Text('$label: ', style: AppTextStyles.body),
        Flexible(
          child: InkWell(
            onTap: () => _open(context, target),
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.body.copyWith(
                color: Theme.of(context).colorScheme.primary,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Phone row: tapping copies the number so it can be pasted into a dialer or
/// a chat.
class _PhoneLine extends StatelessWidget {
  const _PhoneLine({required this.value});

  final String value;

  Future<void> _copy(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: value));
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Phone number copied')));
  }

  @override
  Widget build(BuildContext context) {
    if (value.isEmpty) {
      return Text('Phone: Not added', style: AppTextStyles.body);
    }
    return Row(
      children: [
        Text('Phone: ', style: AppTextStyles.body),
        Flexible(
          child: InkWell(
            onTap: () => _copy(context),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.body,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Icon(
                  Icons.copy_outlined,
                  size: 16,
                  semanticLabel: 'Copy phone number',
                  color: Theme.of(context).colorScheme.primary,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

String _linkedinShown(String raw) {
  final handle = linkedinHandle(raw);
  return handle.isEmpty ? '' : 'linkedin.com/in/$handle';
}
