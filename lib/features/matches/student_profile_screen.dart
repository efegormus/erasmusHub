import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/text_utils.dart';
import '../../models/student.dart';
import '../../models/user_profile.dart';
import '../../services/repositories/profile_repository.dart';
import '../../shared/widgets/empty_view.dart';
import '../../shared/widgets/error_view.dart';
import '../../shared/widgets/loading_view.dart';
import '../../shared/widgets/user_avatar.dart';
import '../profile/widgets/contact_links.dart';
import '../profile/widgets/profile_info_row.dart';

/// Read-only profile of another student, opened from a Matches card.
/// Shows their name, studies and contact links; never their e-mail address.
/// [student] is the Matches entry the user tapped. It adds the exchange
/// (host university and term) and is optional when the screen is opened by link.
class StudentProfileScreen extends StatefulWidget {
  const StudentProfileScreen({
    super.key,
    required this.studentId,
    this.student,
  });

  final String studentId;
  final Student? student;

  @override
  State<StudentProfileScreen> createState() => _StudentProfileScreenState();
}

class _StudentProfileScreenState extends State<StudentProfileScreen> {
  late Future<UserProfile?> _profile;

  @override
  void initState() {
    super.initState();
    _profile = _load();
  }

  Future<UserProfile?> _load() =>
      context.read<ProfileRepository>().getProfile(widget.studentId);

  void _retry() {
    setState(() {
      _profile = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.student?.name ?? 'Student')),
      body: SafeArea(
        child: FutureBuilder<UserProfile?>(
          future: _profile,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const LoadingView(message: 'Loading profile…');
            }
            if (snapshot.hasError) {
              return ErrorView(
                title: 'Could not load this profile',
                onRetry: _retry,
              );
            }
            final profile = snapshot.data;
            if (profile == null) {
              return const EmptyView(
                icon: Icons.person_off_outlined,
                title: 'Profile not found',
                message: 'This student has no profile yet.',
              );
            }
            return _StudentProfileContent(
              profile: profile,
              student: widget.student,
            );
          },
        ),
      ),
    );
  }
}

class _StudentProfileContent extends StatelessWidget {
  const _StudentProfileContent({required this.profile, this.student});

  final UserProfile profile;
  final Student? student;

  @override
  Widget build(BuildContext context) {
    final exchange = student;
    final name = capitalizeWords(profile.name);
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
                  UserAvatar(name: name, radius: 32),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: AppTextStyles.title),
                        const SizedBox(height: AppSpacing.xs),
                        Chip(
                          label: Text((exchange?.status ?? profile.status).label),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              ProfileInfoRow(
                label: 'Home university',
                value: profile.homeUniversity.isEmpty
                    ? 'Not added'
                    : profile.homeUniversity,
              ),
              const SizedBox(height: AppSpacing.md),
              ProfileInfoRow(
                label: 'Major · Double major / minor',
                value: profile.minor.isEmpty
                    ? normalizeDepartment(profile.major)
                    : '${normalizeDepartment(profile.major)} · '
                          '${normalizeDepartment(profile.minor)}',
              ),
              if (exchange != null && exchange.hostUniversity.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                ProfileInfoRow(
                  label: 'Exchange',
                  value: '${exchange.hostUniversity} · ${exchange.term}',
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              Text('Contact links', style: AppTextStyles.title),
              const SizedBox(height: AppSpacing.sm),
              ContactLinksSection(
                instagram: profile.instagram,
                linkedin: profile.linkedin,
                phone: profile.phone,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Contact links are visible to signed-in students only.',
                style: AppTextStyles.label.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
