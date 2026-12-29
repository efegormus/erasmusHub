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
import '../../shared/widgets/error_view.dart';
import '../../core/utils/post_permissions.dart';
import '../../core/utils/student_matches.dart';
import '../../core/utils/text_utils.dart';
import 'student_card.dart';

/// First option of the department picker: every student of the chosen
/// university, whatever the department.
const kAllDepartments = 'All Departments';

/// Matches (12): students who went to, are going to or study at the chosen
/// university, from the same department (wireframe page 13).
class MatchesScreen extends StatefulWidget {
  const MatchesScreen({super.key});

  @override
  State<MatchesScreen> createState() => _MatchesScreenState();
}

class _MatchesScreenState extends State<MatchesScreen> {
  String? _selectedUniversity;
  String? _selectedDepartment;

  @override
  Widget build(BuildContext context) {
    final snapshot = context.watch<AsyncSnapshot<List<Student>>>();
    final hosts = context.watch<List<University>?>();
    final uid = context.watch<SessionProvider>().session?.uid;
    final major = normalizeDepartment(
      context.watch<ProfileProvider>().profile?.major ?? '',
    );
    if (snapshot.hasError) {
      return const Scaffold(body: ErrorView(title: 'Could not load matches'));
    }
    final directory = snapshot.data;
    if (directory == null || hosts == null) {
      return const Scaffold(body: LoadingView());
    }
    final universities = _universityNames(hosts, directory);
    final departmentNames = {
      major,
      for (final s in directory) normalizeDepartment(s.department),
    }.where((name) => name.isNotEmpty).toList()..sort();
    final departments = [kAllDepartments, ...departmentNames];
    final university = universities.contains(_selectedUniversity)
        ? _selectedUniversity
        : _firstHost(directory, universities, uid) ?? universities.firstOrNull;
    final department = departments.contains(_selectedDepartment)
        ? _selectedDepartment!
        : major.isNotEmpty
        ? major
        : kAllDepartments;
    final allDepartments = department == kAllDepartments;
    final matches = matchesFor(
      directory,
      university: university ?? '',
      ownUid: uid,
      department: allDepartments ? null : department,
    );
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
                        label: 'University',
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
            if (matches.isEmpty)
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
                            ? 'No students from this university yet.'
                            : 'No students from this university and '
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
                  itemCount: matches.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, i) => Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: StudentCard(
                        student: matches[i].student,
                        label: matches[i].label,
                        onTap: () => context.push(
                          AppRoutes.student(matches[i].student.id),
                          extra: matches[i].student,
                        ),
                      ),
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

  /// Names in the list, the profiles and the exchanges can differ in Turkish
  /// letters, so every university is offered once, preferably as in the list.
  List<String> _universityNames(
    List<University> listed,
    List<Student> students,
  ) {
    final names = <String, String>{};
    for (final name in [
      for (final u in listed) u.name,
      for (final s in students) s.hostUniversity,
      for (final s in students) s.homeUniversity,
    ]) {
      final key = normalizeUniversityName(name);
      if (key.isNotEmpty) names.putIfAbsent(key, () => name);
    }
    return names.values.toList()..sort();
  }

  /// The host university of the first other student, as written in [names].
  String? _firstHost(List<Student> students, List<String> names, String? uid) {
    for (final student in students) {
      final host = normalizeUniversityName(student.hostUniversity);
      if (student.id == uid || host.isEmpty) continue;
      return names.firstWhere((n) => normalizeUniversityName(n) == host);
    }
    return null;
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
        // The closed field has one line; show that a long name continues.
        selectedItemBuilder: (context) => [
          for (final option in options)
            Text(option, maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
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
