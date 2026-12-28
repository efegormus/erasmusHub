import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/router/app_routes.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/link_utils.dart';
import '../../core/utils/validators.dart';
import '../../models/exchange_experience.dart';
import '../../providers/profile_provider.dart';
import '../../services/account_deletion_service.dart';
import '../../services/repositories/auth_repository.dart';
import '../../services/repositories/place_repository.dart';
import '../../services/repositories/post_repository.dart';
import '../../services/repositories/profile_repository.dart';
import '../auth/auth_error_messages.dart';
import '../posts/add_exchange_screen.dart';
import 'widgets/experience_card.dart';

/// Profile (edit mode): details form, experience cards with remove, contacts.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _major;
  late final TextEditingController _minor;
  late final TextEditingController _instagram;
  late final TextEditingController _linkedin;
  late final TextEditingController _phone;
  late ExchangeStatus _status;
  bool _saving = false;
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    // The form starts from the profile loaded by ProfileProvider.
    final p = context.read<ProfileProvider>().profile;
    _name = TextEditingController(text: p?.name ?? '');
    _major = TextEditingController(text: p?.major ?? '');
    _minor = TextEditingController(text: p?.minor ?? '');
    _instagram = TextEditingController(
      text: instagramHandle(p?.instagram ?? ''),
    );
    _linkedin = TextEditingController(text: linkedinHandle(p?.linkedin ?? ''));
    _phone = TextEditingController(text: p?.phone ?? '');
    _status = p?.status ?? ExchangeStatus.planning;
  }

  @override
  void dispose() {
    _name.dispose();
    _major.dispose();
    _minor.dispose();
    _instagram.dispose();
    _linkedin.dispose();
    _phone.dispose();
    super.dispose();
  }

  /// Adds or updates an experience in Firestore and reports a failure.
  Future<bool> _saveExperience(ExchangeExperience experience) async {
    final provider = context.read<ProfileProvider>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      await provider.saveExperience(experience);
      return true;
    } catch (error) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(authErrorMessage(error))));
      return false;
    }
  }

  Future<void> _removeExperience(ExchangeExperience experience) async {
    final provider = context.read<ProfileProvider>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      await provider.deleteExperience(experience.id);
    } catch (error) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(authErrorMessage(error))));
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          duration: const Duration(seconds: 7),
          content: Text('${experience.hostUniversity} removed'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => _saveExperience(experience),
          ),
        ),
      );
  }

  Future<void> _openExchange([ExchangeExperience? existing]) async {
    final result = await context.push<AddExchangeResult>(
      AppRoutes.addExchange,
      extra: existing,
    );
    if (!mounted || result == null) return;
    await _saveExperience(result.experience.copyWith(status: result.status));
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) return;
    final provider = context.read<ProfileProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final current = provider.profile;
    if (current == null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Your profile is not loaded yet. Please try again.'),
          ),
        );
      return;
    }
    setState(() => _saving = true);
    try {
      await provider.save(
        current.copyWith(
          name: _name.text.trim(),
          major: _major.text.trim(),
          minor: _minor.text.trim(),
          status: _status,
          instagram: instagramHandle(_instagram.text),
          linkedin: linkedinHandle(_linkedin.text),
          phone: _phone.text.trim(),
        ),
      );
    } catch (error) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(authErrorMessage(error))));
      if (mounted) setState(() => _saving = false);
      return;
    }
    if (!mounted) return;
    setState(() => _saving = false);
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Profile updated'),
        content: const Text('Your changes were saved.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.profile);
    }
  }

  Future<void> _deleteAccount() async {
    final password = await showDialog<String>(
      context: context,
      builder: (context) => const _DeleteAccountDialog(),
    );
    if (password == null || !mounted) return;
    final service = AccountDeletionService(
      auth: context.read<AuthRepository>(),
      profiles: context.read<ProfileRepository>(),
      posts: context.read<PostRepository>(),
      places: context.read<PlaceRepository>(),
    );
    final profiles = context.read<ProfileProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final uid = profiles.profile?.id;
    if (uid == null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Your profile is not loaded yet. Please try again.'),
          ),
        );
      return;
    }
    setState(() => _deleting = true);
    try {
      // Password check, then the user's data, then the Auth account last.
      await service.deleteAccount(uid: uid, password: password);
    } catch (error) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(_deletionMessage(error))));
      if (mounted) setState(() => _deleting = false);
      return;
    }
    router.go(AppRoutes.login);
  }

  /// Data problems get their own message; password and Auth problems use the
  /// shared sign-in messages.
  String _deletionMessage(Object error) {
    if (error is! AccountDataException) return authErrorMessage(error);
    final cause = error.cause;
    final offline =
        cause is TimeoutException ||
        (cause is FirebaseException &&
            (cause.code == 'unavailable' ||
                cause.code == 'network-request-failed'));
    return offline
        ? 'No connection. Try again when you are online.'
        : 'Could not delete all your data. Please try again.';
  }

  @override
  Widget build(BuildContext context) {
    final experiences =
        context.watch<ProfileProvider>().profile?.experiences ??
        const <ExchangeExperience>[];
    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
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
                    TextFormField(
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Full name'),
                      validator: Validators.required,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      controller: _major,
                      decoration: const InputDecoration(labelText: 'Major'),
                      validator: Validators.department,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      controller: _minor,
                      decoration: const InputDecoration(
                        labelText: 'Double major / minor (optional)',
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
                      onSelectionChanged: (s) =>
                          setState(() => _status = s.first),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'Erasmus+/Exchange Experiences',
                      style: AppTextStyles.title,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    if (experiences.isEmpty)
                      Text(
                        'No experiences yet.',
                        style: AppTextStyles.body.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      )
                    else
                      Column(
                        children: [
                          for (final experience in experiences)
                            Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.sm,
                              ),
                              child: ExperienceCard(
                                experience: experience,
                                onEdit: () => _openExchange(experience),
                                onDelete: () => _removeExperience(experience),
                              ),
                            ),
                        ],
                      ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => _openExchange(),
                        icon: const Icon(Icons.add),
                        label: const Text('Add exchange'),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Contact links (optional)',
                      style: AppTextStyles.title,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextFormField(
                      controller: _instagram,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        labelText: 'Instagram',
                        prefixText: '@',
                        hintText: 'username',
                      ),
                      validator: validateInstagramHandle,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      controller: _linkedin,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'LinkedIn',
                        prefixText: 'linkedin.com/in/',
                        hintText: 'username',
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                      ),
                      validator: validateLinkedinHandle,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Phone number',
                        hintText: '+90 555 111 22 33',
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                        helperText: 'Include the country code.',
                      ),
                      validator: validatePhoneNumber,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Save changes'),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextButton(
                      onPressed: _deleting ? null : _deleteAccount,
                      style: TextButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                      ),
                      child: const Text('Delete account'),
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

/// Asks for the password again: Firebase needs a recent sign-in to delete.
class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Delete your account?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Your profile and personal data will be removed permanently. '
            'This cannot be undone.',
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _password,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Confirm with your password',
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _password.text.isEmpty
              ? null
              : () => Navigator.of(context).pop(_password.text),
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
          ),
          child: const Text('Delete'),
        ),
      ],
    );
  }
}
