import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/link_utils.dart';
import '../../../services/link_launcher.dart';

/// The three contact rows (Instagram, LinkedIn, Phone) of a profile. Shared by
/// the signed-in user's own profile and another student's profile.
class ContactLinksSection extends StatelessWidget {
  const ContactLinksSection({
    super.key,
    required this.instagram,
    required this.linkedin,
    required this.phone,
  });

  final String instagram;
  final String linkedin;
  final String phone;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: ContactLink(
            label: 'Instagram',
            value: instagramUri(instagram) == null
                ? instagram.trim()
                : '@${instagramHandle(instagram)}',
            uri: instagramUri(instagram),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: ContactLink(
            label: 'LinkedIn',
            value: linkedinUri(linkedin) == null
                ? linkedin.trim()
                : _linkedinShown(linkedin),
            uri: linkedinUri(linkedin),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: PhoneLine(value: phone),
        ),
      ],
    );
  }
}

/// A contact row: a tappable link when the saved text is a valid address
/// ([uri] is not null), plain text otherwise, so a typo never opens something
/// unexpected.
class ContactLink extends StatelessWidget {
  const ContactLink({
    super.key,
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
class PhoneLine extends StatelessWidget {
  const PhoneLine({super.key, required this.value});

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
