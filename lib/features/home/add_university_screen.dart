import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/data/university_data.dart';
import '../../core/router/app_routes.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/validators.dart';
import '../../models/university.dart';
import '../../providers/university_provider.dart';
import '../../services/repositories/university_repository.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_snack_bar.dart';
import '../../shared/widgets/app_text_field.dart';
import '../posts/widgets/form_widgets.dart';

/// Add university (screen 15): name, country and city of a missing university.
/// Reached from Home and from Sign-up step 2. Saves to Firestore through
/// UniversityProvider; a name that already exists is shown on the field.
class AddUniversityScreen extends StatefulWidget {
  const AddUniversityScreen({super.key});

  @override
  State<AddUniversityScreen> createState() => _AddUniversityScreenState();
}

class _AddUniversityScreenState extends State<AddUniversityScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _city = TextEditingController();
  String? _country;

  /// Blocks a second submit while saving.
  bool _saving = false;

  /// Normalized name Firestore reported as taken, shown as a field error
  /// until the user changes the name.
  String? _takenName;

  /// After the first submit, errors update while the user edits.
  AutovalidateMode _autovalidate = AutovalidateMode.disabled;

  @override
  void dispose() {
    _name.dispose();
    _city.dispose();
    super.dispose();
  }

  String? _validateName(String? value) {
    final error =
        Validators.required(value) ?? Validators.minLength(2)(value?.trim());
    if (error != null) return error;
    return University.normalizeName(value!) == _takenName
        ? 'This university is already in the list.'
        : null;
  }

  String? _validateCountry(String? value) =>
      value == null ? 'Please select a country.' : null;

  Future<void> _submit() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) {
      setState(() => _autovalidate = AutovalidateMode.onUserInteraction);
      return;
    }
    setState(() => _saving = true);
    final name = _name.text;
    try {
      final id = await context.read<UniversityProvider>().addUniversity(
        name: name,
        city: _city.text,
        country: _country!,
      );
      if (!mounted) return;
      // The SnackBar lives in the app-wide messenger, so it stays visible
      // on the screen we return to.
      showAppSnackBar(
        context,
        message:
            '${name.trim().replaceAll(RegExp(r'\s+'), ' ')} is now in the list '
            'and can be searched.',
      );
      if (context.canPop()) {
        context.pop(id);
      } else {
        context.go(AppRoutes.home);
      }
    } on DuplicateUniversityException {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _takenName = University.normalizeName(name);
        _autovalidate = AutovalidateMode.onUserInteraction;
      });
      _formKey.currentState!.validate();
      showAppSnackBar(
        context,
        message: 'This university is already in the list.',
        isError: true,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnackBar(
        context,
        message: 'Could not add the university. Please try again.',
        isError: true,
      );
    }
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.home);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: BackButton(onPressed: _back),
      title: const Text('Add university'),
    ),
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Form(
              key: _formKey,
              autovalidateMode: _autovalidate,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Cannot find your university? Add it so others can '
                    'find it too.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppTextField(
                    label: 'University name',
                    hintText: 'e.g. Lund University',
                    controller: _name,
                    validator: _validateName,
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  LabeledField(
                    label: 'Country',
                    child: DropdownButtonFormField<String>(
                      initialValue: _country,
                      isExpanded: true,
                      decoration: dropdownDecoration(context, 'Select country'),
                      validator: _validateCountry,
                      items: [
                        for (final country in kUniversityCountries)
                          DropdownMenuItem(
                            value: country,
                            child: Text(country),
                          ),
                      ],
                      onChanged: (value) => setState(() => _country = value),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    label: 'City',
                    hintText: 'e.g. Lund',
                    controller: _city,
                    validator: Validators.required,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _submit(),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: 'Add university',
                    isLoading: _saving,
                    onPressed: _saving ? null : _submit,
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
