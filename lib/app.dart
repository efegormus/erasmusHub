import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'providers/settings_provider.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'providers/session_provider.dart';

class ErasmusHubApp extends StatefulWidget {
  const ErasmusHubApp({super.key, this.router});

  final GoRouter? router;

  @override
  State<ErasmusHubApp> createState() => _ErasmusHubAppState();
}

class _ErasmusHubAppState extends State<ErasmusHubApp> {
  GoRouter? _ownedRouter;

  @override
  void initState() {
    super.initState();
    if (widget.router == null) {
      _ownedRouter = createAppRouter(session: context.read<SessionProvider>());
    }
  }

  @override
  void dispose() {
    _ownedRouter?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    darkTheme: AppTheme.dark,
    themeMode: context.watch<SettingsProvider>().themeMode,
    title: 'ErasmusHub',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    routerConfig: widget.router ?? _ownedRouter!,
  );
}
