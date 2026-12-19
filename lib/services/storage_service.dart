import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/finance_model.dart';
import '../models/payroll_model.dart';
import '../models/task_model.dart';
import '../models/user_model.dart';
import 'localization_service.dart';

class StorageService {
  static const String _kUserKey = 'tica_user';
  static const String _kTasksKey = 'tica_tasks';
  static const String _kWorkLogsKey = 'tica_work_logs';
  static const String _kWorkLogsPrefix = 'tica_work_logs_';
  static const String _kSalaryConfigKey = 'tica_salary_config';
  static const String _kEmployeesKey = 'tica_employees';
  static const String _kActiveEmpIdKey = 'tica_active_emp_id';
  static const String _kThemeModeKey = 'tica_theme_mode';
  static const String _kLanguageKey = 'tica_language';
  static const String _kWeekStartKey = 'tica_week_start_day';
  static const String _kFinanceTxKey = 'tica_finance_transactions';

  static Future<AppUser> loadUser() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kUserKey);
    if (raw != null) {
      try {
        return AppUser.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {}
    }
    return const AppUser();
  }

  static Future<void> saveUser(AppUser user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kUserKey, jsonEncode(user.toJson()));
  }

  static Future<bool> loadDarkMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kThemeModeKey) ?? false;
  }

  static Future<void> saveDarkMode(bool isDark) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kThemeModeKey, isDark);
  }

  static Future<AppLanguage> loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(_kLanguageKey);
    return AppLanguage.fromCode(code);
  }

  static Future<void> saveLanguage(AppLanguage lang) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLanguageKey, lang.code);
  }

  static Future<int> loadWeekStartDay() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_kWeekStartKey) ?? 1; // 1=Mon, 7=Sun, 6=Sat
  }

  static Future<void> saveWeekStartDay(int day) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kWeekStartKey, day);
  }

  static Future<SalaryConfig> loadSalaryConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kSalaryConfigKey);
    if (raw != null) {
      try {
        return SalaryConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {}
    }
    return const SalaryConfig();
  }

  static Future<void> saveSalaryConfig(SalaryConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kSalaryConfigKey, jsonEncode(config.toJson()));
  }

  static Future<List<Employee>> loadEmployees() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kEmployeesKey);
    if (raw != null) {
      try {
        final list = jsonDecode(raw) as List<dynamic>;
        final parsed = list
            .map((e) => Employee.fromJson(e as Map<String, dynamic>))
            .toList();
        if (parsed.isNotEmpty) return parsed;
      } catch (_) {}
    }
    return const [
      Employee(id: 'emp_default', name: 'ខ្ញុំ (Me)', role: ''),
    ];
  }

  static Future<void> saveEmployees(List<Employee> employees) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kEmployeesKey,
      jsonEncode(employees.map((e) => e.toJson()).toList()),
    );
  }

  static Future<String> loadActiveEmployeeId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kActiveEmpIdKey) ?? 'emp_default';
  }

  static Future<void> saveActiveEmployeeId(String id) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kActiveEmpIdKey, id);
  }

  /// Loads work logs cleanly with NO pre-seeded sample/demo data on fresh installs.
  static Future<Map<String, WorkLog>> loadEmployeeWorkLogs(String empId) async {
    final prefs = await SharedPreferences.getInstance();
    final key = _kWorkLogsPrefix + empId;
    String? raw = prefs.getString(key);
    if (raw == null && empId == 'emp_default') {
      raw = prefs.getString(_kWorkLogsKey);
    }
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final result = <String, WorkLog>{};
          decoded.forEach((k, v) {
            if (v is Map<String, dynamic>) {
              result[k] = WorkLog.fromJson(v);
            }
          });
          return result;
        } else if (decoded is List<dynamic>) {
          final result = <String, WorkLog>{};
          for (final item in decoded) {
            if (item is Map<String, dynamic>) {
              final log = WorkLog.fromJson(item);
              final dKey = _formatDateKey(log.date);
              result[dKey] = log;
            }
          }
          return result;
        }
      } catch (_) {}
    }
    return {};
  }

  static Future<void> saveEmployeeWorkLogs(
      String empId, Map<String, WorkLog> logs) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(logs.map((k, v) => MapEntry(k, v.toJson())));
    await prefs.setString(_kWorkLogsPrefix + empId, encoded);
    if (empId == 'emp_default') {
      await prefs.setString(_kWorkLogsKey, encoded);
    }
  }

  /// Loads tasks cleanly with NO pre-seeded sample/demo tasks on fresh installs.
  static Future<List<Task>> loadTasks() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kTasksKey);
    if (raw != null) {
      try {
        final list = jsonDecode(raw) as List<dynamic>;
        return list
            .map((e) => Task.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {}
    }
    return [];
  }

  static Future<void> saveTasks(List<Task> tasks) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kTasksKey,
      jsonEncode(tasks.map((e) => e.toJson()).toList()),
    );
  }

  /// Loads monthly income & expense transactions cleanly (no demo records).
  static Future<List<FinanceTransaction>> loadTransactions() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kFinanceTxKey);
    if (raw != null) {
      try {
        final list = jsonDecode(raw) as List<dynamic>;
        return list
            .map((e) => FinanceTransaction.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {}
    }
    return [];
  }

  static Future<void> saveTransactions(
      List<FinanceTransaction> transactions) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kFinanceTxKey,
      jsonEncode(transactions.map((e) => e.toJson()).toList()),
    );
  }

  /// Clears all saved work logs, tasks, and income/expense records cleanly.
  static Future<void> clearAllUserData() async {
    final prefs = await SharedPreferences.getInstance();
    final keysToRemove = prefs.getKeys().where((k) =>
        k == _kTasksKey ||
        k == _kWorkLogsKey ||
        k == _kFinanceTxKey ||
        k.startsWith(_kWorkLogsPrefix));
    for (final k in keysToRemove.toList()) {
      await prefs.remove(k);
    }
  }

  static String _formatDateKey(DateTime d) {
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }
}
