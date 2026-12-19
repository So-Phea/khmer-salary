import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'models/finance_model.dart';
import 'models/payroll_model.dart';
import 'models/task_model.dart';
import 'models/user_model.dart';
import 'screens/analytics_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/finance_screen.dart';
import 'screens/payroll_screen.dart';
import 'screens/profile_screen.dart';
import 'services/exchange_rate_service.dart';
import 'services/localization_service.dart';
import 'services/storage_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
    ),
  );
  runApp(const TicaApp());
}

class TicaApp extends StatefulWidget {
  const TicaApp({super.key});

  @override
  State<TicaApp> createState() => _TicaAppState();
}

class _TicaAppState extends State<TicaApp> {
  AppUser _user = const AppUser();
  List<Task> _tasks = [];
  List<FinanceTransaction> _transactions = [];
  SalaryConfig _salaryConfig = const SalaryConfig();
  AppLanguage _language = AppLanguage.khmer;
  bool _isDarkMode = false;
  int _resetRevision = 0;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    final user = await StorageService.loadUser();
    final tasks = await StorageService.loadTasks();
    final transactions = await StorageService.loadTransactions();
    var config = await StorageService.loadSalaryConfig();
    final lang = await StorageService.loadLanguage();
    final isDark = await StorageService.loadDarkMode();
    final cachedRates = await ExchangeRateService.getCachedRates();

    config = config.copyWith(
      krwToKhrRate: cachedRates.krwToKhr,
      krwToUsdRate: cachedRates.krwToUsd,
      krwToThbRate: cachedRates.krwToThb,
    );

    if (mounted) {
      setState(() {
        _user = user;
        _tasks = tasks;
        _transactions = transactions;
        _salaryConfig = config;
        _language = lang;
        _isDarkMode = isDark;
      });
    }

    // Auto-fetch fresh live rates from international market in background
    ExchangeRateService.fetchLiveRates().then((live) {
      if (mounted) {
        setState(() {
          _salaryConfig = _salaryConfig.copyWith(
            krwToKhrRate: live.krwToKhr,
            krwToUsdRate: live.krwToUsd,
            krwToThbRate: live.krwToThb,
          );
        });
        StorageService.saveSalaryConfig(_salaryConfig);
      }
    });
  }

  Future<void> _updateUser(AppUser user) async {
    setState(() => _user = user);
    await StorageService.saveUser(user);
  }

  Future<void> _updateSalaryConfig(SalaryConfig config) async {
    setState(() => _salaryConfig = config);
    await StorageService.saveSalaryConfig(config);
  }

  Future<void> _updateLanguage(AppLanguage lang) async {
    setState(() => _language = lang);
    await StorageService.saveLanguage(lang);
  }

  Future<void> _toggleDarkMode(bool isDark) async {
    setState(() => _isDarkMode = isDark);
    await StorageService.saveDarkMode(isDark);
  }

  Future<void> _saveTask(Task task) async {
    final idx = _tasks.indexWhere((t) => t.id == task.id);
    final updated = List<Task>.from(_tasks);
    if (idx >= 0) {
      updated[idx] = task;
    } else {
      updated.insert(0, task);
    }
    setState(() => _tasks = updated);
    await StorageService.saveTasks(updated);
  }

  Future<void> _toggleTaskCompletion(String id) async {
    final updated = _tasks
        .map((t) => t.id == id ? t.copyWith(isCompleted: !t.isCompleted) : t)
        .toList();
    setState(() => _tasks = updated);
    await StorageService.saveTasks(updated);
  }

  Future<void> _deleteTask(String id) async {
    final updated = _tasks.where((t) => t.id != id).toList();
    setState(() => _tasks = updated);
    await StorageService.saveTasks(updated);
  }

  Future<void> _saveTransaction(FinanceTransaction tx) async {
    final idx = _transactions.indexWhere((t) => t.id == tx.id);
    final updated = List<FinanceTransaction>.from(_transactions);
    if (idx >= 0) {
      updated[idx] = tx;
    } else {
      updated.insert(0, tx);
    }
    setState(() => _transactions = updated);
    await StorageService.saveTransactions(updated);
  }

  Future<void> _deleteTransaction(String id) async {
    final updated = _transactions.where((t) => t.id != id).toList();
    setState(() => _transactions = updated);
    await StorageService.saveTransactions(updated);
  }

  Future<void> _resetAllData() async {
    await StorageService.clearAllUserData();
    if (mounted) {
      setState(() {
        _tasks = [];
        _transactions = [];
        _resetRevision++;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final lightTheme = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF1D4ED8),
        brightness: Brightness.light,
        primary: const Color(0xFF1D4ED8),
        secondary: const Color(0xFFD97706),
      ),
      scaffoldBackgroundColor: const Color(0xFFF1F5F9),
    );

    final darkTheme = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF2563EB),
        brightness: Brightness.dark,
        primary: const Color(0xFF3B82F6),
        secondary: const Color(0xFFF59E0B),
      ),
      scaffoldBackgroundColor: const Color(0xFF0B1120),
    );

    return MaterialApp(
      title: LocalizationService.tr(_language, 'app_title'),
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: _isDarkMode ? ThemeMode.dark : ThemeMode.light,
      home: MainNavigationShell(
        user: _user,
        tasks: _tasks,
        transactions: _transactions,
        salaryConfig: _salaryConfig,
        language: _language,
        isDarkMode: _isDarkMode,
        resetRevision: _resetRevision,
        onSaveTask: _saveTask,
        onToggleTask: _toggleTaskCompletion,
        onDeleteTask: _deleteTask,
        onSaveTransaction: _saveTransaction,
        onDeleteTransaction: _deleteTransaction,
        onUpdateUser: _updateUser,
        onUpdateConfig: _updateSalaryConfig,
        onUpdateLanguage: _updateLanguage,
        onToggleDarkMode: _toggleDarkMode,
        onResetAllData: _resetAllData,
      ),
    );
  }
}

class MainNavigationShell extends StatefulWidget {
  final AppUser user;
  final List<Task> tasks;
  final List<FinanceTransaction> transactions;
  final SalaryConfig salaryConfig;
  final AppLanguage language;
  final bool isDarkMode;
  final int resetRevision;
  final ValueChanged<Task> onSaveTask;
  final ValueChanged<String> onToggleTask;
  final ValueChanged<String> onDeleteTask;
  final ValueChanged<FinanceTransaction> onSaveTransaction;
  final ValueChanged<String> onDeleteTransaction;
  final ValueChanged<AppUser> onUpdateUser;
  final ValueChanged<SalaryConfig> onUpdateConfig;
  final ValueChanged<AppLanguage> onUpdateLanguage;
  final ValueChanged<bool> onToggleDarkMode;
  final Future<void> Function() onResetAllData;

  const MainNavigationShell({
    super.key,
    required this.user,
    required this.tasks,
    required this.transactions,
    required this.salaryConfig,
    required this.language,
    required this.isDarkMode,
    required this.resetRevision,
    required this.onSaveTask,
    required this.onToggleTask,
    required this.onDeleteTask,
    required this.onSaveTransaction,
    required this.onDeleteTransaction,
    required this.onUpdateUser,
    required this.onUpdateConfig,
    required this.onUpdateLanguage,
    required this.onToggleDarkMode,
    required this.onResetAllData,
  });

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  // Open directly on Payroll & Work-Hours Calendar tab (index 2) for instant access!
  int _currentIndex = 2;

  String _tr(String key) => LocalizationService.tr(widget.language, key);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final screens = [
      DashboardScreen(
        user: widget.user,
        tasks: widget.tasks,
        language: widget.language,
        onSaveTask: widget.onSaveTask,
        onToggleTask: widget.onToggleTask,
        onDeleteTask: widget.onDeleteTask,
      ),
      FinanceScreen(
        transactions: widget.transactions,
        salaryConfig: widget.salaryConfig,
        language: widget.language,
        onSaveTransaction: widget.onSaveTransaction,
        onDeleteTransaction: widget.onDeleteTransaction,
      ),
      PayrollScreen(
        key: ValueKey('payroll_${widget.resetRevision}'),
        salaryConfig: widget.salaryConfig,
        language: widget.language,
        onUpdateConfig: widget.onUpdateConfig,
        onUpdateLanguage: widget.onUpdateLanguage,
      ),
      AnalyticsScreen(
        tasks: widget.tasks,
        language: widget.language,
      ),
      ProfileScreen(
        user: widget.user,
        salaryConfig: widget.salaryConfig,
        language: widget.language,
        isDarkMode: widget.isDarkMode,
        onUpdateUser: widget.onUpdateUser,
        onUpdateConfig: widget.onUpdateConfig,
        onUpdateLanguage: widget.onUpdateLanguage,
        onToggleDarkMode: widget.onToggleDarkMode,
        onResetAllData: widget.onResetAllData,
      ),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (idx) {
          HapticFeedback.selectionClick();
          setState(() => _currentIndex = idx);
        },
        height: 66,
        backgroundColor: isDark ? const Color(0xFF0F172A) : Colors.white,
        indicatorColor: const Color(0xFF2563EB).withValues(alpha: 0.16),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.check_box_outlined),
            selectedIcon:
                const Icon(Icons.check_box_rounded, color: Color(0xFF2563EB)),
            label: _tr('tab_dashboard'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: const Icon(Icons.account_balance_wallet_rounded,
                color: Color(0xFF059669)),
            label: _tr('tab_finance'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.payments_outlined),
            selectedIcon:
                const Icon(Icons.payments_rounded, color: Color(0xFF2563EB)),
            label: _tr('tab_payroll'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.bar_chart_outlined),
            selectedIcon:
                const Icon(Icons.bar_chart_rounded, color: Color(0xFF2563EB)),
            label: _tr('tab_analytics'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline_rounded),
            selectedIcon:
                const Icon(Icons.person_rounded, color: Color(0xFF2563EB)),
            label: _tr('tab_profile'),
          ),
        ],
      ),
    );
  }
}
