import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/models.dart';
import '../api/televoris_api.dart';
import '../state/workspace_controller.dart';
import '../theme.dart';
import 'account_screen.dart';
import 'history_screen.dart';
import 'plans_screen.dart';
import 'preferences_screen.dart';
import 'workspace/workspace_screen.dart';

/// Signed-in home: Create, History, Plans, Preferences and Profile tabs.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  final _history = GlobalKey<HistoryScreenState>();
  final _plans = GlobalKey<PlansScreenState>();
  final _preferences = GlobalKey<PreferencesScreenState>();
  final _account = GlobalKey<AccountScreenState>();
  late final WorkspaceController _workspace = WorkspaceController(
    context.read<TelevorisApi>(),
  );

  @override
  void dispose() {
    _workspace.dispose();
    super.dispose();
  }

  void _select(int i) {
    if (i == _tab) return;
    setState(() => _tab = i);
    // Keep lists fresh when coming back to them.
    if (i == 1) _history.currentState?.refresh();
    if (i == 2) _plans.currentState?.refresh();
    if (i == 3) _preferences.currentState?.refresh();
    if (i == 4) _account.currentState?.refresh();
  }

  void _openFromHistory(HistoryEntry entry) {
    _workspace.openScript(entry.script.id, latestVideo: entry.latestVideo);
    setState(() => _tab = 0);
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _workspace,
      child: ListenableBuilder(
        listenable: _workspace,
        builder: (context, child) => PopScope(
          // Back goes to the Create tab, then back through Video -> Script -> Idea, and only
          // then leaves the app.
          canPop: _tab == 0 && _workspace.step == WorkspaceStep.idea,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            if (_tab != 0) {
              setState(() => _tab = 0);
            } else {
              _workspace.goTo(WorkspaceStep.values[_workspace.step.index - 1]);
            }
          },
          child: child!,
        ),
        child: Scaffold(
          body: IndexedStack(
            index: _tab,
            children: [
              const WorkspaceScreen(),
              HistoryScreen(key: _history, onOpenScript: _openFromHistory),
              PlansScreen(key: _plans),
              PreferencesScreen(key: _preferences),
              AccountScreen(key: _account),
            ],
          ),
          bottomNavigationBar: _FloatingBar(
            child: NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: _select,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.auto_awesome_outlined),
                  selectedIcon: Icon(Icons.auto_awesome),
                  label: 'Create',
                ),
                NavigationDestination(
                  icon: Icon(Icons.video_library_outlined),
                  selectedIcon: Icon(Icons.video_library),
                  label: 'History',
                ),
                NavigationDestination(
                  icon: Icon(Icons.workspace_premium_outlined),
                  selectedIcon: Icon(Icons.workspace_premium),
                  label: 'Plans',
                ),
                NavigationDestination(
                  icon: Icon(Icons.tune_outlined),
                  selectedIcon: Icon(Icons.tune),
                  label: 'Preferences',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person_outline_rounded),
                  selectedIcon: Icon(Icons.person_rounded),
                  label: 'Profile',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Frosted, rounded container that floats the navigation bar above the page.
class _FloatingBar extends StatelessWidget {
  const _FloatingBar({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(26);
    return ColoredBox(
      color: scheme.surface,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: scheme.lift,
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.glass,
                    borderRadius: radius,
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  // The bar's own safe-area inset is already handled above.
                  child: MediaQuery.removePadding(
                    context: context,
                    removeBottom: true,
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
