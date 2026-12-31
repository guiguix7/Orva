import 'dart:async';

import 'package:flutter/material.dart';

import 'core/domain/orva_calculations.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/database/gamification_repository.dart';
import 'core/database/orva_repository.dart';
import 'core/domain/onboarding.dart';
import 'core/logging/orva_diagnostics.dart';
import 'core/platform/app_icon_bridge.dart';
import 'core/platform/reminder_service.dart';
import 'core/platform/widget_bridge.dart';
import 'core/platform/widget_sync.dart';
import 'core/theme/orva_theme.dart';
import 'core/widgets/orva_skeleton.dart';
import 'features/calendar/calendar_page.dart';
import 'features/checklists/checklists_page.dart';
import 'features/comparison/comparison_page.dart';
import 'features/goals/goals_page.dart';
import 'features/habits/habits_page.dart';
import 'features/home/home_page.dart';
import 'features/more/more_page.dart';
import 'features/onboarding/onboarding_page.dart';
import 'features/onboarding/onboarding_state.dart';
import 'features/routine/weekly_routine_page.dart';
import 'features/security/lock_screen.dart';
import 'features/studies/study_page.dart';

class OrvaApp extends ConsumerStatefulWidget {
  const OrvaApp({super.key});

  @override
  ConsumerState<OrvaApp> createState() => _OrvaAppState();
}

class _OrvaAppState extends ConsumerState<OrvaApp> with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final GlobalKey<_MainShellState> _shellKey = GlobalKey<_MainShellState>();
  Timer? _clock;
  Timer? _widgetRefresh;
  StreamSubscription<String>? _widgetRoutes;
  late final WidgetSyncService _widgetSync;
  String? _pendingWidgetRoute;
  bool _routeScheduled = false;
  DateTime _now = DateTime.now();
  // Estado de desbloqueio da sessão atual. Começa travado; é liberado pela
  // LockScreen (via PIN/biometria). Reaberturas e retomadas do segundo plano
  // voltam a travar quando o bloqueio está ativo (ver didChangeAppLifecycleState).
  bool _unlockedThisSession = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    _widgetSync = WidgetSyncService(ref);
    OrvaWidgetBridge.initialize();
    _widgetRoutes = OrvaWidgetBridge.routes.listen(_handleWidgetRoute);
    // Widgets are refreshed on launch, when returning to the app and on a slow
    // foreground timer. They always display their last snapshot time.
    _widgetRefresh = Timer.periodic(const Duration(minutes: 10), (_) {
      unawaited(_widgetSync.refresh());
    });
    unawaited(_bootstrapWidgets());
  }

  Future<void> _bootstrapWidgets() async {
    try {
      await ref.read(databaseReadyProvider.future);
      final gate = await ref.read(onboardingGateProvider.future);
      // Onboarding and terms acceptance must finish before progression or
      // widget work writes anything or routes the user into the app.
      if (gate.access != OnboardingAccess.ready) return;
      await _reconcileProgression();
      await _widgetSync.refresh();
      final route = await OrvaWidgetBridge.consumeInitialRoute();
      if (route != null && mounted) _handleWidgetRoute(route);
    } catch (error, stackTrace) {
      OrvaDiagnostics.instance.recordException(
        error,
        stackTrace,
        category: 'widget-bootstrap',
        module: 'home-widgets',
        severity: DiagnosticSeverity.warning,
      );
    }
  }

  void _handleWidgetRoute(String route) {
    _pendingWidgetRoute = route;
    _schedulePendingRoute();
  }

  Future<void> _reconcileProgression() async {
    try {
      final repository = ref.read(repositoryProvider);
      await repository.reconcileGamification();
      final state = await repository.loadGamificationState();
      await OrvaAppIconBridge.apply(state.appIconId);
      await OrvaReminderService.sync(repo: repository, state: state);
    } catch (error, stackTrace) {
      OrvaDiagnostics.instance.recordException(
        error,
        stackTrace,
        category: 'progression',
        module: 'gamification',
        severity: DiagnosticSeverity.warning,
      );
    }
  }

  bool get _routesAllowed {
    final gate = ref.read(onboardingGateProvider).asData?.value;
    if (gate?.access != OnboardingAccess.ready) return false;
    final lock = ref.read(lockEnabledProvider);
    final enabled = lock.asData?.value;
    if (enabled == null) return false;
    return !enabled || _unlockedThisSession;
  }

  void _handleOnboardingCompleted() {
    unawaited(_bootstrapWidgets());
  }

  Future<bool> _isOnboardingReady() async {
    try {
      final gate = await ref.read(onboardingGateProvider.future);
      return gate.access == OnboardingAccess.ready;
    } catch (_) {
      return false;
    }
  }

  Future<void> _syncInBackground({required bool reconcile}) async {
    if (!await _isOnboardingReady()) return;
    if (reconcile) await _reconcileProgression();
    await _widgetSync.refresh();
  }

  void _schedulePendingRoute() {
    if (_pendingWidgetRoute == null || _routeScheduled) return;
    if (!_routesAllowed) return;
    _routeScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _routeScheduled = false;
      _openPendingRoute();
    });
  }

  Future<void> _openPendingRoute() async {
    if (!mounted || _pendingWidgetRoute == null) return;
    if (!_routesAllowed) return;
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;
    final route = _pendingWidgetRoute!;
    _pendingWidgetRoute = null;
    final page = switch (route) {
      'new_block' => const CalendarPage(openNewBlockOnStart: true),
      'new_task' => const ChecklistsPage(openAddTodayOnStart: true),
      'google' => const CalendarPage(openGoogleSheetOnStart: true),
      'tasks' => const ChecklistsPage(),
      'goals' => const GoalsPage(),
      'comparison' => const ComparisonPage(),
      'habits' => const HabitsPage(),
      'study' => const StudyPage(),
      'agenda' => const CalendarPage(),
      'routine' => const WeeklyRoutinePage(),
      // today/progress open the app on Home; there is no separate destination.
      _ => null,
    };
    if (page == null) return;
    await navigator.push(MaterialPageRoute<void>(builder: (_) => page));
    // Returning from a widget/shortcut destination reloads Home and the main
    // tabs so edits made there are not stale.
    if (mounted) _shellKey.currentState?.refreshData();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() => _now = DateTime.now());
      unawaited(_syncInBackground(reconcile: true));
      _schedulePendingRoute();
    }
    if (state == AppLifecycleState.paused && mounted) {
      // Ao voltar do segundo plano, a tela de bloqueio reaparece se o
      // bloqueio estiver ativo (checado de novo no build via lockEnabledProvider).
      setState(() => _unlockedThisSession = false);
      unawaited(_syncInBackground(reconcile: false));
    }
  }

  @override
  void dispose() {
    _clock?.cancel();
    _widgetRefresh?.cancel();
    _widgetRoutes?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Widget _buildUnlockedContent() {
    if (_unlockedThisSession) return MainShell(key: _shellKey);
    return ref
        .watch(lockEnabledProvider)
        .when(
          data: (lockEnabled) => lockEnabled
              ? LockScreen(
                  onUnlocked: () {
                    setState(() => _unlockedThisSession = true);
                    _schedulePendingRoute();
                  },
                )
              : MainShell(key: _shellKey),
          loading: () => const _LoadingScreen(),
          // Falha ao ler a preferência de bloqueio não deve trancar o usuário fora do app.
          error: (error, stack) => MainShell(key: _shellKey),
        );
  }

  @override
  Widget build(BuildContext context) {
    final ready = ref.watch(databaseReadyProvider);
    final accentId =
        ref.watch(accentPaletteProvider).asData?.value ??
        OrvaAccentPalette.defaultId;
    OrvaColors.applyAccent(accentId);
    final themeName = ref.watch(themeNameProvider).asData?.value ?? 'light';
    final themeMode = switch (themeName) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      'dayNight' => isNightTheme(_now) ? ThemeMode.dark : ThemeMode.light,
      _ => ThemeMode.light,
    };
    if (_pendingWidgetRoute != null && _routesAllowed) {
      _schedulePendingRoute();
    }
    return MaterialApp(
      title: 'Orva',
      navigatorKey: _navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: buildOrvaLightTheme(),
      darkTheme: buildOrvaDarkTheme(),
      themeMode: themeMode,
      home: ready.when(
        data: (_) => ref
            .watch(onboardingGateProvider)
            .when(
              data: (gate) => switch (gate.access) {
                OnboardingAccess.onboarding => OnboardingFlow(
                  mode: OnboardingFlowMode.full,
                  onCompleted: _handleOnboardingCompleted,
                ),
                OnboardingAccess.termsOnly => OnboardingFlow(
                  mode: OnboardingFlowMode.termsOnly,
                  onCompleted: _handleOnboardingCompleted,
                ),
                OnboardingAccess.ready => _buildUnlockedContent(),
              },
              loading: () => const _LoadingScreen(),
              error: (error, stack) => _StartupError(error: error),
            ),
        loading: () => const _LoadingScreen(),
        error: (error, stack) => _StartupError(error: error),
      ),
    );
  }
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();
  @override
  Widget build(BuildContext context) => const OrvaStartupSkeleton();
}

class _StartupError extends StatelessWidget {
  const _StartupError({required this.error});
  final Object error;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: OrvaColors.error, size: 44),
            const SizedBox(height: 12),
            Text(
              'Não foi possível abrir o Orva',
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text('$error', textAlign: TextAlign.center),
          ],
        ),
      ),
    ),
  );
}

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});
  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  int _selectedIndex = 0;
  int _navigationRevision = 0;

  /// Lets pushed destinations (widgets, shortcuts) ask the tabs to reload.
  void refreshData() => setState(() => _navigationRevision++);

  void _goTo(int index) => setState(() {
    _selectedIndex = index;
    _navigationRevision++;
  });

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(onNavigate: _goTo, refreshSignal: _navigationRevision),
      CalendarPage(refreshSignal: _navigationRevision),
      ChecklistsPage(refreshSignal: _navigationRevision),
      GoalsPage(refreshSignal: _navigationRevision),
      const MorePage(),
    ];
    return PopScope<Object?>(
      // At the root, Android may exit normally. From another main tab, the
      // first Back returns to Home instead of closing the app accidentally.
      canPop: _selectedIndex == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _selectedIndex != 0) _goTo(0);
      },
      child: Scaffold(
        body: IndexedStack(index: _selectedIndex, children: pages),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: _goTo,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.wb_sunny_outlined),
              selectedIcon: Icon(Icons.wb_sunny),
              label: 'Hoje',
            ),
            NavigationDestination(
              icon: Icon(Icons.calendar_month_outlined),
              selectedIcon: Icon(Icons.calendar_month),
              label: 'Agenda',
            ),
            NavigationDestination(
              icon: Icon(Icons.checklist_outlined),
              selectedIcon: Icon(Icons.checklist),
              label: 'Checklists',
            ),
            NavigationDestination(
              icon: Icon(Icons.flag_outlined),
              selectedIcon: Icon(Icons.flag),
              label: 'Metas',
            ),
            NavigationDestination(
              icon: Icon(Icons.grid_view_outlined),
              selectedIcon: Icon(Icons.grid_view_rounded),
              label: 'Mais',
            ),
          ],
        ),
      ),
    );
  }
}
