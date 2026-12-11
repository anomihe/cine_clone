import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/app_api.dart';
import '../api/models.dart';
import '../state/auth_controller.dart';
import '../state/workspace_controller.dart';
import '../utils/app_logger.dart';
import 'account_screen.dart';
import 'explore_screen.dart';
import 'history_screen.dart';
import 'plans_screen.dart';
import 'workspace/workspace_screen.dart';

/// Google Flow–inspired 5-Tab Shell:
/// 0. Explore ("Flow TV" Showcase & Studio Vault)
/// 1. Script  (Unified Project Studio — AI Director Chat & Storyboard)
/// 2. Image   (Unified Project Studio — Imagen Ingredients & Keyframes)
/// 3. Video   (Unified Project Studio — Veo Cinema & Scenebuilder)
/// 4. Profile (Plan & daily allowance, Library, AI Preferences, Legal)
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  final Set<int> _activatedTabs = {0};

  final _explore = GlobalKey<ExploreScreenState>();
  final _account = GlobalKey<AccountScreenState>();

  late final WorkspaceController _workspace = WorkspaceController(
    context.read<AppApi>(),
  );

  static const _tabNames = [
    'ExploreScreen (Explore Tab)',
    'WorkspaceScreen (Script Mode)',
    'WorkspaceScreen (Image Mode)',
    'WorkspaceScreen (Video Mode)',
    'AccountScreen (Profile Tab)',
  ];

  @override
  void initState() {
    super.initState();
    AppLogger.screenEnter(_tabNames[0]);
    _workspace.addListener(_watchUsage);
    _auth = context.read<AuthController>()..addListener(_applyPlanLimits);
    _applyPlanLimits();
  }

  late final AuthController _auth;
  bool _wasBusy = false;

  /// Keeps the studio's length pickers inside the free plan video cap.
  void _applyPlanLimits() {
    final usage = _auth.usage;
    _workspace.setMaxVideoSeconds(
      usage != null && usage.limitsApply ? usage.maxVideoSeconds : null,
    );
  }

  /// Reloads the free plan allowance whenever an AI request finishes, so the
  /// "left today" pills stay accurate.
  void _watchUsage() {
    final ws = _workspace;
    final busy =
        ws.chatPending || ws.generating || ws.generatingImage || ws.submitting;
    if (_wasBusy && !busy && mounted) {
      context.read<AuthController>().refreshUsage();
    }
    _wasBusy = busy;
  }

  @override
  void dispose() {
    AppLogger.screenLeave(_tabNames[_tab]);
    _workspace.removeListener(_watchUsage);
    _auth.removeListener(_applyPlanLimits);
    _workspace.dispose();
    super.dispose();
  }

  int _tabForMode(StudioMode mode) => switch (mode) {
    StudioMode.script => 1,
    StudioMode.image => 2,
    StudioMode.video => 3,
  };

  void _select(int i, {String? prompt}) {
    if (prompt != null && prompt.isNotEmpty) {
      _workspace.startWithIdea(prompt);
    }

    if (i == 1) _workspace.setMode(StudioMode.script);
    if (i == 2) _workspace.setMode(StudioMode.image);
    if (i == 3) _workspace.setMode(StudioMode.video);

    if (i == _tab) return;

    AppLogger.screenLeave(_tabNames[_tab]);
    final firstTime = _activatedTabs.add(i);
    if (i >= 1 && i <= 3) {
      _activatedTabs.addAll(const {1, 2, 3});
    }
    setState(() => _tab = i);
    AppLogger.screenEnter(_tabNames[i]);

    if (!firstTime) {
      if (i == 0) _explore.currentState?.refresh();
      if (i == 4) _account.currentState?.refresh();
    }
  }

  void _openFromHistory(HistoryEntry entry) {
    _workspace.openScript(entry.script.id, latestVideo: entry.latestVideo);
    _select(1);
  }

  Future<void> _openLibrary(BuildContext context) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        settings: const RouteSettings(name: 'HistoryScreen'),
        builder: (ctx) => Scaffold(
          body: SafeArea(
            top: false,
            child: HistoryScreen(
              onOpenScript: (entry) {
                Navigator.of(ctx).pop();
                _openFromHistory(entry);
              },
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openPlans(BuildContext context) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        settings: const RouteSettings(name: 'PlansScreen'),
        builder: (_) => const PlansScreen(),
      ),
    );
    _explore.currentState?.refresh();
    _account.currentState?.refresh();
  }

  @override
  Widget build(BuildContext context) {
    // Tabs 1 (Script), 2 (Image), and 3 (Video) share one live Studio child index (1) in IndexedStack
    // so switching across creative modes keeps full scroll & composer state seamlessly.
    final stackIndex = switch (_tab) {
      0 => 0,
      1 || 2 || 3 => 1,
      _ => 2,
    };
    final studioActivated =
        _activatedTabs.contains(1) ||
        _activatedTabs.contains(2) ||
        _activatedTabs.contains(3);

    return ChangeNotifierProvider.value(
      value: _workspace,
      child: ListenableBuilder(
        listenable: _workspace,
        builder: (context, child) => PopScope(
          canPop: _tab == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            if (_tab != 0) {
              _select(0);
            }
          },
          child: child!,
        ),
        child: Scaffold(
          body: IndexedStack(
            index: stackIndex,
            children: [
              // Stack 0: Explore ("Flow TV" Showcase)
              ExploreScreen(
                key: _explore,
                onOpenMode: (mode) => _select(_tabForMode(mode)),
                onRemixShowcase: (item) {
                  _workspace.applyShowcase(item);
                  _select(_tabForMode(item.mode));
                },
                onOpenScript: _openFromHistory,
                onOpenLibrary: () => _openLibrary(context),
                onOpenPlans: () => _openPlans(context),
                onOpenProfile: () => _select(4),
              ),

              // Stack 1: Unified Google Flow Studio (Script • Image • Video)
              studioActivated
                  ? WorkspaceScreen(
                      onModeChanged: (mode) {
                        final targetTab = _tabForMode(mode);
                        if (_tab != targetTab) {
                          AppLogger.screenLeave(_tabNames[_tab]);
                          setState(() => _tab = targetTab);
                          AppLogger.screenEnter(_tabNames[targetTab]);
                        }
                      },
                      onOpenPlans: () => _openPlans(context),
                      onOpenLibrary: () => _openLibrary(context),
                    )
                  : const SizedBox.shrink(),

              // Stack 2: Profile (Credits, Plans, Solana Wallet, Library & Settings)
              _activatedTabs.contains(4)
                  ? AccountScreen(
                      key: _account,
                      onOpenLibrary: () => _openLibrary(context),
                    )
                  : const SizedBox.shrink(),
            ],
          ),
          bottomNavigationBar: _FloatingNav(
            child: NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: (i) => _select(i),
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.explore_outlined),
                  selectedIcon: Icon(Icons.explore_rounded),
                  label: 'Explore',
                ),
                NavigationDestination(
                  icon: Icon(Icons.chat_bubble_outline_rounded),
                  selectedIcon: Icon(Icons.chat_bubble_rounded),
                  label: 'Script',
                ),
                NavigationDestination(
                  icon: Icon(Icons.auto_awesome_outlined),
                  selectedIcon: Icon(Icons.auto_awesome_rounded),
                  label: 'Image',
                ),
                NavigationDestination(
                  icon: Icon(Icons.movie_filter_outlined),
                  selectedIcon: Icon(Icons.movie_filter_rounded),
                  label: 'Video',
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

class _FloatingNav extends StatelessWidget {
  const _FloatingNav({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Docked to the bottom edge with a hairline: quiet chrome that never
    // floats over content.
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(top: false, child: child),
    );
  }
}
