import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../services/preferences_service.dart';

/// Saves the selected tab on the device and opens the app on it next time.
/// Logging out removes the saved tab together with the other account data
/// (CacheService).
class LastTabKeeper extends StatefulWidget {
  const LastTabKeeper({
    super.key,
    required this.navigationShell,
    required this.restore,
    required this.child,
  });

  final StatefulNavigationShell navigationShell;
  final bool restore;
  final Widget child;

  @override
  State<LastTabKeeper> createState() => _LastTabKeeperState();
}

class _LastTabKeeperState extends State<LastTabKeeper> {
  /// The tab bar can be built again while the app is open, for example after
  /// "Go to Home" on an unknown link. The router lives as long as the app
  /// session, so each router restores the tab only once.
  static final _restored = Expando<bool>();

  bool _tabChanged = false;

  @override
  void initState() {
    super.initState();
    final router = GoRouter.of(context);
    if (_restored[router] ?? false) return;
    _restored[router] = true;
    if (widget.restore) unawaited(_restore());
  }

  Future<void> _restore() async {
    final int tab;
    try {
      tab = await context.read<PreferencesService>().readLastTab();
    } catch (_) {
      return; // A broken preference store just means starting on Home.
    }
    // The student may have opened another tab or page in the meantime.
    if (!mounted || _tabChanged || !widget.restore) return;
    if (tab != widget.navigationShell.currentIndex) {
      widget.navigationShell.goBranch(tab);
    }
  }

  @override
  void didUpdateWidget(LastTabKeeper oldWidget) {
    super.didUpdateWidget(oldWidget);
    final tab = widget.navigationShell.currentIndex;
    if (tab == oldWidget.navigationShell.currentIndex) return;
    _tabChanged = true;
    unawaited(_save(tab));
  }

  Future<void> _save(int tab) async {
    try {
      await context.read<PreferencesService>().writeLastTab(tab);
    } catch (_) {
      // The tabs still work if saving fails.
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
