import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_routes.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/app_button.dart';

import 'package:provider/provider.dart';

import '../../services/repositories/auth_repository.dart';
import '../../shared/widgets/app_snack_bar.dart';
import 'auth_error_messages.dart';
import 'resend_countdown.dart';

/// Verify email (05), two states from wireframe page 6.
/// Waiting: the link was just sent and Resend is locked for 3 minutes.
/// Not verified: shown when "I verified my email" is tapped before
/// verifying; Resend becomes available.
class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({
    super.key,
    this.email,
    this.sendFailed = false,
    this.notVerified = false,
  });

  final bool sendFailed;

  /// True when an unverified account got here by logging in or restoring a
  /// session: no link was just sent, so the page starts in the not verified
  /// state and Resend is available.
  final bool notVerified;

  /// Shown in the message when sign-up passes it as `?email=`.
  final String? email;

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  late final String? _initialUid;
  bool _busy = false;
  final _countdown = ResendCountdown(const Duration(minutes: 3));
  late bool _notVerified;
  late bool _sendFailed;

  @override
  void initState() {
    super.initState();
    _sendFailed = widget.sendFailed;
    _notVerified = widget.notVerified && !_sendFailed;
    if (!_sendFailed && !_notVerified) _countdown.start();
    _initialUid = context.read<AuthRepository>().currentSession?.uid;
  }

  @override
  void dispose() {
    _countdown.dispose();
    super.dispose();
  }

  Future<void> _changeEmail() async {
    if (_busy) return;
    final auth = context.read<AuthRepository>();
    setState(() => _busy = true);
    try {
      final uid = auth.currentSession?.uid;
      if (uid != null && uid != _initialUid) {
        context.go(AppRoutes.login);
        return;
      }
      if (uid != null) await auth.signOut();
      if (mounted) context.go(AppRoutes.signUpAccount);
    } catch (error) {
      if (mounted) {
        showAppSnackBar(
          context,
          message: authErrorMessage(error),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _request({bool resend = false}) async {
    if (_busy || (resend && _countdown.isRunning)) return;
    final auth = context.read<AuthRepository>();
    final uid = auth.currentSession?.uid;
    if (uid == null || uid != _initialUid) {
      context.go(AppRoutes.login);
      return;
    }
    setState(() => _busy = true);
    try {
      if (resend) {
        await auth.sendEmailVerification();
      } else {
        await auth.refreshSession();
      }
      if (!mounted || ModalRoute.isCurrentOf(context) != true) return;
      if (auth.currentSession?.uid != uid) {
        context.go(AppRoutes.login);
      } else if (resend) {
        setState(() {
          _notVerified = false;
          _sendFailed = false;
        });
        _countdown.start();
        showAppSnackBar(context, message: 'A new verification link was sent.');
      } else if (auth.currentSession!.emailVerified) {
        context.go(AppRoutes.home);
      } else {
        setState(() => _notVerified = true);
        _countdown.stop();
      }
    } catch (error) {
      if (mounted) {
        showAppSnackBar(
          context,
          message: resend && _isTooManyRequests(error)
              ? 'Too many requests. Please wait a few minutes before '
                    'requesting another email.'
              : authErrorMessage(error),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static bool _isTooManyRequests(Object error) =>
      error is FirebaseException && error.code == 'too-many-requests';

  @override
  Widget build(BuildContext context) {
    final email =
        context.read<AuthRepository>().currentSession?.email?.trim() ??
        widget.email?.trim();
    final hasEmail = email != null && email.isNotEmpty;
    final secondary = AppTextStyles.body.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: ValueListenableBuilder<int>(
                valueListenable: _countdown,
                builder: (context, _, _) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: AppSpacing.xl),
                    Icon(
                      Icons.mark_email_unread_outlined,
                      size: 64,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Verify your email',
                      style: AppTextStyles.heading,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    if (_sendFailed) ...[
                      Text(
                        'Could not send the verification email. Tap Resend link to try again.',
                        style: secondary,
                        textAlign: TextAlign.center,
                      ),
                    ] else if (_notVerified) ...[
                      Text(
                        'Your email is not verified yet. Please open the '
                        'link we sent.',
                        style: AppTextStyles.body.copyWith(
                          color: Theme.of(context).colorScheme.error,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Check your spam folder too.',
                        style: secondary,
                        textAlign: TextAlign.center,
                      ),
                    ] else ...[
                      Text(
                        'Verification link sent to',
                        style: secondary,
                        textAlign: TextAlign.center,
                      ),
                      Text(
                        hasEmail ? email : 'your university email',
                        style: AppTextStyles.body.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Open the link in your email, then come back here and '
                        'tap “I verified my email”.',
                        style: secondary,
                        textAlign: TextAlign.center,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xl),
                    AppButton(
                      label: 'I verified my email',
                      onPressed: _busy ? null : _request,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppButton(
                      label: 'Resend link',
                      outlined: true,
                      onPressed: _busy || _countdown.isRunning
                          ? null
                          : () => _request(resend: true),
                    ),
                    if (_countdown.isRunning) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'You can request a new link in ${_countdown.label}',
                        style: AppTextStyles.label.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    TextButton(
                      onPressed: _busy ? null : _changeEmail,
                      child: const Text('Change email'),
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
