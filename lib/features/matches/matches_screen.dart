import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:provider/provider.dart';

import '../../models/university.dart';
import '../../providers/profile_provider.dart';
import '../../providers/session_provider.dart';
import '../../shared/widgets/loading_view.dart';
import '../../core/router/app_routes.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../models/student.dart';
import '../../models/post.dart';
import '../../shared/widgets/error_view.dart';
import '../../models/user_profile.dart';
import '../../core/utils/text_utils.dart';
import 'student_card.dart';

/// First option of the department picker: every returned student of the
/// chosen host university, whatever the department.
const kAllDepartments = 'All Departments';

/// Matches (12): students with at least one Returned exchange at the chosen
/// host university and the same department (wireframe page 13).
class MatchesScreen extends StatefulWidget {
  const MatchesScreen({super.key});

  @override
  State<MatchesScreen> createState() => _MatchesScreenState();
}

class _MatchesScreenState extends State<MatchesScreen> {
  String? _selectedUniversity;
  String? _selectedDepartment;

  void _showContact(String label, String value) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('$label: $value')));
  }

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<List<Student>?>();
    final hosts = context.watch<List<University>?>();
    final uid = context.watch<SessionProvider>().session?.uid;
    final major = normalizeDepartment(
      context.watch<ProfileProvider>().profile?.major ?? '',
    );
    if (directory == null &&
        context.watch<AsyncSnapshot<List<Post>>>().hasError) {
      return const Scaffold(body: ErrorView(title: 'Could not load matches'));
    }
    if (directory == null || hosts == null) {
      return const Scaffold(body: LoadingView());
    }
    final universities = {
      for (final u in hosts) u.name,
      for (final s in directory) s.hostUniversity,
    }.toList()..sort();
    final departmentNames = {
      if (major.isNotEmpty) major,
      for (final s in directory) normalizeDepartment(s.department),
    }.toList()..sort();
    final departments = [kAllDepartments, ...departmentNames];
    final university = universities.contains(_selectedUniversity)
        ? _selectedUniversity!
        : directory.firstOrNull?.hostUniversity ?? universities.firstOrNull;
    final department = departments.contains(_selectedDepartment)
        ? _selectedDepartment!
        : major.isNotEmpty
        ? major
        : kAllDepartments;
    final allDepartments = department == kAllDepartments;
    final students = directory
        .where(
          (s) =>
              s.id != uid &&
              s.status == ExchangeStatus.returned &&
              s.hostUniversity == university &&
              (allDepartments || normalizeDepartment(s.department) == department),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Matches')),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.all(AppSpacing.md),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (university != null)
                      _picker(
                        label: 'Host university',
                        value: university,
                        options: universities,
                        onChanged: (v) =>
                            setState(() => _selectedUniversity = v),
                      ),
                    const SizedBox(height: AppSpacing.md),
                    _picker(
                      label: 'Department',
                      value: department,
                      options: departments,
                      onChanged: (v) => setState(() => _selectedDepartment = v),
                    ),
                  ],
                ),
              ),
            ),
            if (students.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.groups,
                        size: 48,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        allDepartments
                            ? 'No returned students from this university yet.'
                            : 'No returned students from this university and '
                                  'department yet.',
                        style: AppTextStyles.body.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      OutlinedButton(
                        onPressed: () => context.go(AppRoutes.home),
                        child: const Text('Browse other universities'),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                sliver: SliverList.separated(
                  itemCount: students.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, i) => Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: StudentCard(
                        student: students[i],
                        onContact: _showContact,
                        onTap: () => context.push(
                          AppRoutes.student(students[i].id),
                          extra: students[i],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (students.any((s) => s.hasContacts))
                SliverPadding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  sliver: SliverToBoxAdapter(
                    child: Text(
                      'Contact links are visible to signed-in students only.',
                      style: AppTextStyles.label.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _picker({
    required String label,
    required String value,
    required List<String> options,
    required ValueChanged<String> onChanged,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(label, style: AppTextStyles.label),
      const SizedBox(height: 6),
      DropdownButtonFormField<String>(
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        items: [
          for (final option in options)
            DropdownMenuItem(value: option, child: Text(option)),
        ],
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      ),
    ],
  );
}
