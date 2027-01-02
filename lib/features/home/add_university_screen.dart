import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/data/countries.dart';
import '../../core/router/app_routes.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/validators.dart';
import '../../models/university.dart';
import '../../providers/university_provider.dart';
import '../../services/repositories/university_repository.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_snack_bar.dart';
import '../../shared/widgets/app_text_field.dart';
import '../../shared/widgets/search_picker_field.dart';
import '../posts/widgets/form_widgets.dart';

/// Add university (screen 15): name, country and city of a missing university.
/// Reached from Home and from Sign-up step 2. Saves to Firestore through
/// UniversityProvider as not approved; an admin approves it in the Firebase
/// console. A name that already exists is shown on the field.
class AddUniversityScreen extends StatefulWidget {
  const AddUniversityScreen({super.key, this.forSignUp = false});

  /// During sign-up there is no account yet, so nothing can be saved. The
  /// screen then returns the filled-in [University] and the sign-up form sends
  /// it for approval right after the account has been created.
  final bool forSignUp;

  @override
  State<AddUniversityScreen> createState() => _AddUniversityScreenState();
}

class _AddUniversityScreenState extends State<AddUniversityScreen> {
  /// The longest name the security rules accept.
  static const _nameMaxLength = 100;

  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _city = TextEditingController();
  String? _country;

  /// Blocks a second submit while saving.
  bool _saving = false;

  /// Normalized name Firestore reported as taken, shown as a field error
  /// until the user changes the name.
  String? _takenName;
  String _takenMessage = '';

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
    // Counted like the saved name: trimmed, with single spaces.
    final normalized = University.normalizeName(value!);
    if (normalized.length > _nameMaxLength) {
      return 'Use at most $_nameMaxLength characters.';
    }
    return normalized == _takenName ? _takenMessage : null;
  }

  String? _validateCountry(String? value) =>
      value == null ? 'Please select a country.' : null;

  Future<void> _submit() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) {
      setState(() => _autovalidate = AutovalidateMode.onUserInteraction);
      return;
    }
    if (widget.forSignUp) {
      if (context.canPop()) {
        context.pop(
          University(
            id: '',
            // Single spaces, as UniversityProvider saves it.
            name: _name.text.trim().replaceAll(RegExp(r'\s+'), ' '),
            city: _city.text.trim(),
            country: _country!,
          ),
        );
      } else {
        context.go(AppRoutes.signUpAccount);
      }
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
            'Your university was sent for approval. Until it is approved, '
            'only you can see it.',
      );
      if (context.canPop()) {
        context.pop(id);
      } else {
        context.go(AppRoutes.home);
      }
    } on DuplicateUniversityException catch (duplicate) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _takenName = University.normalizeName(name);
        _takenMessage = duplicate.pending
            ? 'This university is already waiting for approval.'
            : 'This university is already in the list.';
        _autovalidate = AutovalidateMode.onUserInteraction;
      });
      _formKey.currentState!.validate();
      showAppSnackBar(context, message: _takenMessage, isError: true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnackBar(
        context,
        message: _isOffline(error)
            ? 'No connection. Try again when you are online.'
            : 'Could not add the university. Please try again.',
        isError: true,
      );
    }
  }

  bool _isOffline(Object error) =>
      error is TimeoutException ||
      error is FirebaseException &&
          const {'unavailable', 'network-request-failed'}.contains(error.code);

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
                    widget.forSignUp
                        ? 'Cannot find your university? Add it here. It is '
                              'sent for approval when you create your account.'
                        : 'Cannot find your university? Add it here. Others '
                              'can find it after it is approved.',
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
                    child: SearchPickerField(
                      initialValue: _country,
                      options: [
                        for (final country in kAllCountries)
                          PickerOption(value: country, label: country),
                      ],
                      hint: 'Select country',
                      searchHint: 'Search country',
                      emptyText: 'No country found.',
                      validator: _validateCountry,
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
