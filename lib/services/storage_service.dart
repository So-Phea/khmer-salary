import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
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
      Employee(id: 'emp_default', name: 'ខ្ញុំ (Me)', role: 'EPS Korea'),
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

  static Future<Map<String, WorkLog>> loadEmployeeWorkLogs(String empId) async {
    final prefs = await SharedPreferences.getInstance();
    final key = empId == 'emp_default'
        ? (_kWorkLogsPrefix + empId)
        : (_kWorkLogsPrefix + empId);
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
    if (empId == 'emp_default') {
      final defaults = _generateDefaultWorkLogs();
      await saveEmployeeWorkLogs(empId, defaults);
      return defaults;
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
    final defaults = _generateDefaultTasks();
    await saveTasks(defaults);
    return defaults;
  }

  static Future<void> saveTasks(List<Task> tasks) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kTasksKey,
      jsonEncode(tasks.map((e) => e.toJson()).toList()),
    );
  }

  static String _formatDateKey(DateTime d) {
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  static Map<String, WorkLog> _generateDefaultWorkLogs() {
    final now = DateTime.now();
    final logs = <String, WorkLog>{};
    for (int day = 1; day <= now.day; day++) {
      final date = DateTime(now.year, now.month, day);
      final key = _formatDateKey(date);
      if (date.weekday == DateTime.sunday) {
        logs[key] = WorkLog(
          date: date,
          status: WorkStatus.restDay,
          regularHours: 0,
          otHours: 0,
          checkIn: null,
          checkOut: null,
          note: 'សម្រាកចុងសប្តាហ៍',
        );
      } else if (date.weekday == DateTime.saturday) {
        logs[key] = WorkLog(
          date: date,
          status: WorkStatus.overtime,
          regularHours: 8.0,
          otHours: 2.5,
          checkIn: '08:00',
          checkOut: '19:30',
          note: 'ថែមម៉ោងថ្ងៃសៅរ៍',
        );
      } else {
        final hasOt = (day % 2 == 1);
        logs[key] = WorkLog(
          date: date,
          status: hasOt ? WorkStatus.overtime : WorkStatus.present,
          regularHours: 8.0,
          otHours: hasOt ? 2.5 : 0.0,
          checkIn: '08:00',
          checkOut: hasOt ? '19:30' : '17:00',
          note: hasOt ? 'ថែមម៉ោង OT 2.5h' : 'ពេញម៉ោង 8h',
        );
      }
    }
    return logs;
  }

  static List<Task> _generateDefaultTasks() {
    final now = DateTime.now();
    return [
      Task(
        id: 'task_1',
        title: 'ពិនិត្យម៉ោងធ្វើការ និងវិក្កយបត្រប្រាក់ខែប្រចាំខែ',
        description: 'ផ្ទៀងផ្ទាត់ម៉ោងធម្មតា និងម៉ោងថែម (OT 1.5x) តាមស្តង់ដារក្រសួងការងារកូរ៉េ',
        dueDate: now,
        dueTime: '18:00',
        priority: TaskPriority.high,
        category: TaskCategory.work,
        isCompleted: false,
      ),
      Task(
        id: 'task_2',
        title: 'ផ្ញើប្រាក់ខែទៅគ្រួសារនៅកម្ពុជា (Remittance)',
        description: 'ពិនិត្យហាងឆេង វ៉ុន (KRW) ទៅ រៀល (KHR) និង ដុល្លារ (USD)',
        dueDate: now.add(const Duration(days: 1)),
        dueTime: '12:30',
        priority: TaskPriority.urgent,
        category: TaskCategory.family,
        isCompleted: false,
      ),
      Task(
        id: 'task_3',
        title: 'ហាត់ប្រាណពេលល្ងាច ៤៥ នាទី (Evening Workout)',
        description: 'រត់ហាត់ប្រាណ ឬ Cardio ដើម្បីសុខភាពល្អ',
        dueDate: now,
        dueTime: '20:00',
        priority: TaskPriority.medium,
        category: TaskCategory.health,
        isCompleted: true,
      ),
    ];
  }
}
