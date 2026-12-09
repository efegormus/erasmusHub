import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/data/posts_data.dart';
import '../../core/router/app_routes.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../models/exchange_experience.dart';
import '../../models/university.dart';
import '../../providers/profile_provider.dart';
import '../../providers/university_provider.dart';
import '../../shared/widgets/error_view.dart';
import '../../shared/widgets/loading_view.dart';
import '../auth/auth_error_messages.dart';
import '../../shared/widgets/search_picker_field.dart';
import 'widgets/confirmation_dialog.dart';
import 'widgets/form_widgets.dart';

/// What the Add exchange form hands back to Edit profile.
typedef AddExchangeResult = ({
  ExchangeExperience experience,
  ExchangeStatus status,
});

/// Add exchange form (screen 14).
///
/// Pops with an [AddExchangeResult] so Edit profile can add it to its list:
/// `final added = await context.push<AddExchangeResult>(AppRoutes.addExchange);`
class AddExchangeScreen extends StatefulWidget {
  const AddExchangeScreen({super.key, this.initialExperience});

  final ExchangeExperience? initialExperience;

  @override
  State<AddExchangeScreen> createState() => _AddExchangeScreenState();
}

class _AddExchangeScreenState extends State<AddExchangeScreen> {
  final _formKey = GlobalKey<FormState>();
  String? _universityId;
  List<University>? _universities;
  bool _loadFailed = false;
  String? _term;
  ExchangeProgram _program = ExchangeProgram.erasmus;
  ExchangeStatus? _status;

  @override
  void initState() {
    super.initState();
    final existing = widget.initialExperience;
    if (existing != null) {
      _term = existing.term;
      _program = existing.program;
      _status = existing.status;
    }
    _loadUniversities();
  }

  /// Loads the shared university list from Firestore. [select] picks a
  /// university that was just added.
  Future<void> _loadUniversities({String? select}) async {
    if (_loadFailed) setState(() => _loadFailed = false);
    try {
      final loaded = await context.read<UniversityProvider>().loadAll();
      if (!mounted) return;
      final list = List.of(loaded);
      final existing = widget.initialExperience;
      if (existing != null &&
          !list.any((u) => u.name == existing.hostUniversity)) {
        // An old experience whose university is no longer in the list.
        list.add(
          University(
            id: _keptId,
            name: existing.hostUniversity,
            city: existing.city,
            country: existing.country,
          ),
        );
      }
      setState(() {
        _universities = list;
        if (select != null) {
          _universityId = select;
        } else if (existing != null && _universityId == null) {
          for (final university in list) {
            if (university.name == existing.hostUniversity) {
              _universityId = university.id;
            }
          }
        }
      });
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  static const _keptId = '_kept';

  Future<void> _addUniversity() async {
    final id = await context.push<String>(AppRoutes.addUniversity);
    if (!mounted || id == null) return;
    await _loadUniversities(select: id);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final university = _universities!.firstWhere((u) => u.id == _universityId);
    final status = _status!;
    final result = (
      experience: ExchangeExperience(
        id:
            widget.initialExperience?.id ??
            'exp${DateTime.now().microsecondsSinceEpoch}',
        hostUniversity: university.name,
        city: university.city,
        country: university.country,
        program: _program,
        term: _term!,
        department: context.read<ProfileProvider>().profile?.major ?? '',
        status: status,
      ),
      status: status,
    );
    await showConfirmationDialog(
      context,
      title: widget.initialExperience == null
          ? 'Exchange added'
          : 'Exchange updated',
      message:
          '${university.name} was saved to your Erasmus+/Exchange experiences.',
    );
    if (!mounted) return;
    if (context.canPop()) {
      context.pop(result);
    } else {
      // Opened by URL: nobody collects the result, so save it here.
      final provider = context.read<ProfileProvider>();
      final messenger = ScaffoldMessenger.of(context);
      final router = GoRouter.of(context);
      try {
        await provider.saveExperience(result.experience);
      } catch (error) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(authErrorMessage(error))));
        return;
      }
      router.go(AppRoutes.editProfile);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.initialExperience == null ? 'Add exchange' : 'Edit exchange',
      ),
    ),
    body: SafeArea(
      child: _loadFailed
          ? ErrorView(
              title: 'Could not load universities',
              message: 'Check your connection and try again.',
              onRetry: _loadUniversities,
            )
          : _universities == null
          ? const LoadingView(message: 'Loading universities…')
          : Align(
              alignment: Alignment.topCenter,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Form(
                    key: _formKey,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Add every exchange you have done or plan to do.',
                          style: AppTextStyles.label,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        LabeledField(
                          label: 'Host university',
                          child: SearchPickerField(
                            // New key so a university added from here shows selected.
                            key: ValueKey(_universityId),
                            initialValue: _universityId,
                            options: [
                              for (final university in _universities!)
                                PickerOption(
                                  value: university.id,
                                  label: university.name,
                                  subtitle: university.location,
                                ),
                            ],
                            hint: 'Select university',
                            searchHint: 'Search university or city',
                            emptyText: 'No university found.',
                            onChanged: (value) => _universityId = value,
                            validator: (value) => value == null
                                ? 'Please select a university.'
                                : null,
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: _addUniversity,
                            child: const Text(
                              'Not in the list? Add a university',
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        LabeledField(
                          label: 'Program',
                          child: SegmentedButton<ExchangeProgram>(
                            segments: [
                              for (final program in ExchangeProgram.values)
                                ButtonSegment(
                                  value: program,
                                  label: Text(program.label),
                                ),
                            ],
                            selected: {_program},
                            onSelectionChanged: (selection) =>
                                setState(() => _program = selection.first),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        LabeledField(
                          label: 'Term',
                          child: DropdownButtonFormField<String>(
                            initialValue: _term,
                            isExpanded: true,
                            decoration: dropdownDecoration(
                              context,
                              'e.g. Spring 2025',
                            ),
                            items: [
                              for (final term in {...kTerms, ?_term})
                                DropdownMenuItem(
                                  value: term,
                                  child: Text(term),
                                ),
                            ],
                            onChanged: (value) => _term = value,
                            validator: (value) =>
                                value == null ? 'Please select a term.' : null,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        FormField<ExchangeStatus>(
                          initialValue: _status,
                          validator: (value) => value == null
                              ? 'Choose Going or Returned.'
                              : null,
                          builder: (field) => LabeledField(
                            label: 'Status',
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                SegmentedButton<ExchangeStatus>(
                                  emptySelectionAllowed: true,
                                  segments: const [
                                    ButtonSegment(
                                      value: ExchangeStatus.planning,
                                      label: Text('Going'),
                                    ),
                                    ButtonSegment(
                                      value: ExchangeStatus.returned,
                                      label: Text('Returned'),
                                    ),
                                  ],
                                  selected: {?field.value},
                                  onSelectionChanged: (selection) {
                                    final value = selection.isEmpty
                                        ? null
                                        : selection.first;
                                    _status = value;
                                    field.didChange(value);
                                  },
                                ),
                                if (field.hasError)
                                  FieldError(field.errorText!),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        FilledButton(
                          onPressed: _save,
                          child: const Text('Save exchange'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    ),
  );
}
