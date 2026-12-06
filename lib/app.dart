import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'providers/settings_provider.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

class ErasmusHubApp extends StatelessWidget {
  const ErasmusHubApp({super.key, this.router});

  final GoRouter? router;

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    darkTheme: AppTheme.dark,
    themeMode: context.watch<SettingsProvider>().themeMode,
    title: 'ErasmusHub',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    routerConfig: router ?? appRouter,
  );
}
