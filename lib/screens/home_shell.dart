import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/models.dart';
import '../api/televoris_api.dart';
import '../state/workspace_controller.dart';
import '../utils/app_logger.dart';
import 'account_screen.dart';
import 'dashboard_screen.dart';
import 'history_screen.dart';
import 'plans_screen.dart';
import 'wallet_screen.dart';
import 'workspace/workspace_screen.dart';

/// Signed-in home shell with 5 primary tabs:
/// 1. Home (Dashboard)
/// 2. Create (AI Studio)
/// 3. Wallet (Center Solana Wallet)
/// 4. History (Library)
/// 5. Profile (Account & Settings)
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  final Set<int> _activatedTabs = {0};

  final _dashboard = GlobalKey<State>();
  final _history = GlobalKey<HistoryScreenState>();
  final _account = GlobalKey<AccountScreenState>();

  late final WorkspaceController _workspace = WorkspaceController(
    context.read<TelevorisApi>(),
  );

  static const _tabNames = [
    'DashboardScreen (Home Tab)',
    'WorkspaceScreen (Create Tab)',
    'WalletScreen (Wallet Tab)',
    'HistoryScreen (History Tab)',
    'AccountScreen (Profile Tab)',
  ];

  @override
  void initState() {
    super.initState();
    AppLogger.screenEnter(_tabNames[0]);
  }

  @override
  void dispose() {
    AppLogger.screenLeave(_tabNames[_tab]);
    _workspace.dispose();
    super.dispose();
  }

  void _select(int i, {String? prompt}) {
    if (prompt != null && prompt.isNotEmpty) {
      _workspace.startWithIdea(prompt);
    }

    if (i == _tab) return;

    AppLogger.screenLeave(_tabNames[_tab]);
    final firstTime = _activatedTabs.add(i);
    setState(() => _tab = i);
    AppLogger.screenEnter(_tabNames[i]);

    // Keep data fresh on subsequent visits (initial visit is handled by initState)
    if (!firstTime) {
      if (i == 3) _history.currentState?.refresh();
      if (i == 4) _account.currentState?.refresh();
    }
  }

  void _openFromHistory(HistoryEntry entry) {
    _workspace.openScript(entry.script.id, latestVideo: entry.latestVideo);
    _select(1); // Switch to Create tab
  }

  Future<void> _openPlans(BuildContext context) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        settings: const RouteSettings(name: 'PlansScreen'),
        builder: (_) => const PlansScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _workspace,
      child: ListenableBuilder(
        listenable: _workspace,
        builder: (context, child) => PopScope(
          // Back navigation:
          // 1. If on Create tab and deep in workspace steps, back steps through Video -> Script -> Idea.
          // 2. If on any tab other than Home, back returns to Home (tab 0).
          // 3. If on Home, allows exiting the app.
          canPop: _tab == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            if (_tab == 1 && _workspace.step != WorkspaceStep.idea) {
              _workspace.goTo(WorkspaceStep.values[_workspace.step.index - 1]);
            } else if (_tab != 0) {
              _select(0);
            }
          },
          child: child!,
        ),
        child: Scaffold(
          body: IndexedStack(
            index: _tab,
            children: [
              // Tab 0: Home / Dashboard
              DashboardScreen(
                key: _dashboard,
                onNavigateToTab: (index, {prompt}) =>
                    _select(index, prompt: prompt),
                onOpenScript: _openFromHistory,
                onOpenPlans: () => _openPlans(context),
              ),

              // Tab 1: Create / Workspace
              _activatedTabs.contains(1)
                  ? const WorkspaceScreen()
                  : const SizedBox.shrink(),

              // Tab 2: Wallet (Center Solana Wallet)
              _activatedTabs.contains(2)
                  ? DexWalletScreen(
                      onOpenPlans: () => _openPlans(context),
                    )
                  : const SizedBox.shrink(),

              // Tab 3: History
              _activatedTabs.contains(3)
                  ? HistoryScreen(
                      key: _history,
                      onOpenScript: _openFromHistory,
                    )
                  : const SizedBox.shrink(),

              // Tab 4: Profile / Account
              _activatedTabs.contains(4)
                  ? AccountScreen(key: _account)
                  : const SizedBox.shrink(),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => _select(i),
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.dashboard_outlined),
                selectedIcon: Icon(Icons.dashboard_rounded),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.auto_awesome_outlined),
                selectedIcon: Icon(Icons.auto_awesome_rounded),
                label: 'Create',
              ),
              NavigationDestination(
                icon: Icon(Icons.account_balance_wallet_outlined),
                selectedIcon: Icon(Icons.account_balance_wallet_rounded),
                label: 'Wallet',
              ),
              NavigationDestination(
                icon: Icon(Icons.video_library_outlined),
                selectedIcon: Icon(Icons.video_library_rounded),
                label: 'History',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person_rounded),
                label: 'Profile',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
