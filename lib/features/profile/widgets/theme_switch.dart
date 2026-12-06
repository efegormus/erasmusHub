import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../providers/settings_provider.dart';
import '../../../shared/widgets/app_snack_bar.dart';

class ThemeSwitch extends StatelessWidget {
  const ThemeSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    return SwitchListTile.adaptive(
      title: const Text('Dark mode'),
      subtitle: Text(
        settings.error == null
            ? 'Saved on this device'
            : 'Could not save or load your theme. Try again.',
      ),
      value: Theme.of(context).brightness == Brightness.dark,
      onChanged: settings.isBusy
          ? null
          : (dark) async {
              final saved = await settings.setThemeMode(
                dark ? ThemeMode.dark : ThemeMode.light,
              );
              if (!saved && context.mounted) {
                showAppSnackBar(
                  context,
                  message: 'Could not save your theme. Please try again.',
                  isError: true,
                );
              }
            },
    );
  }
}
