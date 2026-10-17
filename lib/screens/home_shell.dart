import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/models.dart';
import '../api/televoris_api.dart';
import '../state/workspace_controller.dart';
import 'account_screen.dart';
import 'history_screen.dart';
import 'workspace/workspace_screen.dart';

/// Signed-in home: Create, History and Account tabs.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  final _history = GlobalKey<HistoryScreenState>();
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
    if (i == 2) _account.currentState?.refresh();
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
          // Back goes to the Create tab, then back through Video → Script → Idea, and only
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
              AccountScreen(key: _account),
            ],
          ),
          bottomNavigationBar: NavigationBar(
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
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person),
                label: 'Account',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
