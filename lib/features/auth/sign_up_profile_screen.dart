import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/router/app_routes.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/post_permissions.dart';
import '../../core/utils/validators.dart';
import '../../models/university.dart';
import '../../models/user_profile.dart';
import '../../providers/university_provider.dart';
import '../../services/repositories/auth_repository.dart';
import '../../services/repositories/profile_repository.dart';
import '../../services/repositories/university_repository.dart';
import 'auth_error_messages.dart';
import 'sign_up_credentials.dart';

/// Used only when the Firestore list cannot be loaded (no connection, or the
/// rules do not allow it yet). Written with English letters only so the names
/// match the ones in the `universities` collection.
const _fallbackUniversities = [
  'Sabanci University',
  'Bogazici University',
  'Koc University',
  'Middle East Technical University',
  'Istanbul Technical University',
  'Bilkent University',
];

/// Sign up, step 2 of 2: profile. Creates the Firebase account and the
/// users/{uid} profile document.
class SignUpProfileScreen extends StatefulWidget {
  const SignUpProfileScreen({super.key});

  @override
  State<SignUpProfileScreen> createState() => _SignUpProfileScreenState();
}

class _SignUpProfileScreenState extends State<SignUpProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _major = TextEditingController();
  final _minor = TextEditingController();
  ExchangeStatus _status = ExchangeStatus.planning;
  TextEditingController? _universityField;
  List<String> _universities = _fallbackUniversities;

  /// A university the student added on this form. It is saved only after the
  /// account exists, because the security rules require a signed-in user.
  University? _newUniversity;
  bool _submitting = false;
  SignUpCredentials? _credentials;
  String? _createdUid;

  @override
  void initState() {
    super.initState();
    _loadUniversities();
  }

  /// The home university list is every approved university in Firestore, the
  /// same ones Add exchange offers. The list is public so it also loads before
  /// the student has an account; on any failure the built-in list is used.
  Future<void> _loadUniversities() async {
    try {
      final loaded = await context.read<UniversityProvider>().loadAll();
      final names = <String>{
        for (final university in loaded)
          if (university.name.trim().isNotEmpty) university.name.trim(),
      }.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      if (!mounted || names.isEmpty) return;
      setState(() => _universities = names);
    } catch (_) {
      // Keep the built-in list.
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _major.dispose();
    _minor.dispose();
    super.dispose();
  }

  /// The name as it is written in the list, or null when it is not there.
  /// Upper and lower case, extra spaces and Turkish letters do not matter.
  String? _knownUniversity(String? value) {
    final name = normalizeUniversityName(value ?? '');
    for (final university in [..._universities, ?_newUniversity?.name]) {
      if (normalizeUniversityName(university) == name) return university;
    }
    return null;
  }

  String? _validateUniversity(String? value) {
    final requiredError = Validators.required(value);
    if (requiredError != null) return requiredError;
    return _knownUniversity(value) == null
        ? 'Pick a university from the list or add it below.'
        : null;
  }

  Future<void> _addUniversity() async {
    final added = await context.push<University>(
      '${AppRoutes.addUniversity}?signUp=1',
    );
    if (!mounted || added == null) return;
    setState(() => _newUniversity = null);
    // Already in the list: use that one instead of sending it again.
    final listed = _knownUniversity(added.name);
    if (listed == null) setState(() => _newUniversity = added);
    _universityField?.text = listed ?? added.name;
  }

  Future<void> _createAccount() async {
    if (_submitting || !_formKey.currentState!.validate()) return;
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    // Keep the credentials: the router refreshes once the account exists, and
    // a retry after a failed profile save must not send the student back.
    final extra = GoRouterState.of(context).extra;
    if (extra is SignUpCredentials) _credentials = extra;
    final credentials = _credentials;
    if (credentials == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Please start from step 1.')),
      );
      router.go(AppRoutes.signUpAccount);
      return;
    }
    final auth = context.read<AuthRepository>();
    final profiles = context.read<ProfileRepository>();
    final universities = context.read<UniversityRepository>();
    final homeUniversity = _knownUniversity(_universityField?.text) ?? '';
    setState(() => _submitting = true);
    try {
      // Only this form's own sign-up can be resumed after a failed save.
      if (auth.currentSession != null &&
          auth.currentSession?.uid != _createdUid) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Log out before creating a new account.'),
          ),
        );
        return;
      }
      if (auth.currentSession == null) {
        await auth.signUp(
          email: credentials.email,
          password: credentials.password,
        );
        _createdUid = auth.currentSession?.uid;
      }
      final uid = auth.currentSession?.uid;
      if (uid == null ||
          uid != _createdUid ||
          auth.currentSession?.email?.toLowerCase() !=
              credentials.email.trim().toLowerCase()) {
        throw StateError('Unexpected session after sign up.');
      }
      await profiles.saveProfile(
        UserProfile(
          id: uid,
          name: _name.text.trim(),
          email: credentials.email,
          homeUniversity: homeUniversity,
          major: _major.text.trim(),
          minor: _minor.text.trim(),
          status: _status,
        ),
      );
      if (!mounted || auth.currentSession?.uid != uid) return;
      final added = _newUniversity;
      if (added != null && added.name == homeUniversity) {
        try {
          await universities.createUniversity(added, createdBy: uid);
        } on DuplicateUniversityException {
          // Someone else already sent it; it only waits for approval.
        } catch (_) {
          // The account is ready, so this must not stop the sign-up.
          messenger
            ..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(
                content: Text(
                  'Your university could not be sent for approval. You can '
                  'add it again from Home.',
                ),
              ),
            );
        }
        if (!mounted || auth.currentSession?.uid != uid) return;
      }
      var sent = true;
      try {
        await auth.sendEmailVerification();
      } catch (_) {
        sent = false;
      }
      if (!mounted || auth.currentSession?.uid != uid) return;
      router.go(
        Uri(
          path: AppRoutes.verifyEmail,
          queryParameters: {
            'email': credentials.email,
            if (!sent) 'sendFailed': '1',
          },
        ).toString(),
      );
    } catch (error) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(authErrorMessage(error))));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Your profile')),
      body: SafeArea(
        child: Align(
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
                      'Step 2 of 2 · Profile',
                      style: AppTextStyles.label.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    TextFormField(
                      controller: _name,
                      textInputAction: TextInputAction.next,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Full name'),
                      validator: Validators.required,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Autocomplete<String>(
                      optionsBuilder: (value) {
                        final query = value.text.trim().toLowerCase();
                        if (query.isEmpty) {
                          return const Iterable<String>.empty();
                        }
                        return _universities.where(
                          (u) => u
                              .toLowerCase()
                              .split(' ')
                              .any((word) => word.startsWith(query)),
                        );
                      },
                      fieldViewBuilder:
                          (context, controller, focusNode, onFieldSubmitted) {
                            _universityField = controller;
                            return TextFormField(
                              controller: controller,
                              focusNode: focusNode,
                              decoration: InputDecoration(
                                labelText: 'Home university',
                                hintText: 'Search your university',
                                helperText: _newUniversity == null
                                    ? null
                                    : '${_newUniversity!.name} is sent for '
                                          'approval when you create your '
                                          'account.',
                                helperMaxLines: 4,
                                errorMaxLines: 2,
                                suffixIcon: const Icon(Icons.arrow_drop_down),
                              ),
                              validator: _validateUniversity,
                              onFieldSubmitted: (_) => onFieldSubmitted(),
                            );
                          },
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: _submitting ? null : _addUniversity,
                        child: const Text('+ University not listed? Add it'),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextFormField(
                      controller: _major,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Major',
                        hintText: 'e.g. Computer Science',
                      ),
                      validator: Validators.department,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      controller: _minor,
                      textInputAction: TextInputAction.done,
                      decoration: const InputDecoration(
                        labelText: 'Double major / minor (optional)',
                        hintText: 'e.g. Economics',
                      ),
                      validator: Validators.optionalDepartment,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text('Status', style: AppTextStyles.label),
                    const SizedBox(height: AppSpacing.sm),
                    SegmentedButton<ExchangeStatus>(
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
                      selected: {_status},
                      onSelectionChanged: (selection) =>
                          setState(() => _status = selection.first),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    FormField<bool>(
                      initialValue: false,
                      validator: (accepted) => accepted == true
                          ? null
                          : 'You must accept to create an account.',
                      builder: (field) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CheckboxListTile(
                              value: field.value ?? false,
                              onChanged: field.didChange,
                              controlAffinity: ListTileControlAffinity.leading,
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                'I agree to the processing of my data under '
                                'KVKK and the privacy notice.',
                                style: AppTextStyles.label,
                              ),
                            ),
                            if (field.hasError)
                              Text(
                                field.errorText!,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                  fontSize: 12,
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    FilledButton(
                      onPressed: _submitting ? null : _createAccount,
                      child: _submitting
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Create account'),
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
}
