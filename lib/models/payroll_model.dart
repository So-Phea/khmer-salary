import '../services/korea_minimum_wage_service.dart';

enum WorkStatus {
  present,
  overtime,
  leavePaid,
  absentUnpaid,
  restDay,
}

enum SalaryType {
  hourly,
  daily,
  monthly,
}

class Employee {
  final String id;
  final String name;
  final String role;

  const Employee({
    required this.id,
    required this.name,
    this.role = '',
  });

  Employee copyWith({String? id, String? name, String? role}) {
    return Employee(
      id: id ?? this.id,
      name: name ?? this.name,
      role: role ?? this.role,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'role': role,
      };

  factory Employee.fromJson(Map<String, dynamic> json) {
    return Employee(
      id: json['id']?.toString() ?? 'emp_default',
      name: json['name']?.toString() ?? 'ខ្ញុំ (Me)',
      role: json['role']?.toString() ?? '',
    );
  }
}

class WorkLog {
  final DateTime date;
  final WorkStatus status;
  final double regularHours;
  final double otHours;
  final int lateMinutes;
  final String? checkIn;
  final String? checkOut;
  final String note;

  const WorkLog({
    required this.date,
    this.status = WorkStatus.present,
    this.regularHours = 8.0,
    this.otHours = 0.0,
    this.lateMinutes = 0,
    this.checkIn = '08:00',
    this.checkOut = '17:00',
    this.note = '',
  });

  int get regularMinutesTotal => (regularHours * 60).round();
  int get otMinutesTotal => (otHours * 60).round();

  int get regularHoursPart => regularMinutesTotal ~/ 60;
  int get regularMinutesPart => regularMinutesTotal % 60;

  int get otHoursPart => otMinutesTotal ~/ 60;
  int get otMinutesPart => otMinutesTotal % 60;

  String get formattedRegularDuration {
    final h = regularHoursPart;
    final m = regularMinutesPart;
    if (m == 0) return '${h}h';
    return '${h}h ${m}m';
  }

  String get formattedOtDuration {
    final h = otHoursPart;
    final m = otMinutesPart;
    if (h == 0 && m == 0) return '0h';
    if (m == 0) return '+${h}h';
    if (h == 0) return '+${m}m';
    return '+${h}h${m.toString().padLeft(2, '0')}';
  }

  String get formattedTotalDuration {
    final totalMins = regularMinutesTotal + otMinutesTotal;
    final h = totalMins ~/ 60;
    final m = totalMins % 60;
    if (m == 0) return '${h}h 00m';
    return '${h}h ${m.toString().padLeft(2, '0')}m';
  }

  Map<String, dynamic> toJson() => {
        'date': date.toIso8601String(),
        'status': status.name,
        'regularHours': regularHours,
        'otHours': otHours,
        'lateMinutes': lateMinutes,
        'checkIn': checkIn,
        'checkOut': checkOut,
        'note': note,
      };

  factory WorkLog.fromJson(Map<String, dynamic> json) {
    final statusStr = json['status']?.toString() ?? 'present';
    final status = WorkStatus.values.firstWhere(
      (e) => e.name == statusStr,
      orElse: () => WorkStatus.present,
    );
    return WorkLog(
      date: DateTime.tryParse(json['date']?.toString() ?? '') ?? DateTime.now(),
      status: status,
      regularHours: (json['regularHours'] as num?)?.toDouble() ?? 8.0,
      otHours: (json['otHours'] as num?)?.toDouble() ?? 0.0,
      lateMinutes: (json['lateMinutes'] as num?)?.toInt() ?? 0,
      checkIn: json['checkIn']?.toString(),
      checkOut: json['checkOut']?.toString(),
      note: json['note']?.toString() ?? '',
    );
  }
}

class SalaryConfig {
  final SalaryType type;
  final double baseRate;
  final double otHourlyRate;
  final double lateDeductionPerHour;
  final double krwToKhrRate;
  final double krwToUsdRate;
  final bool autoMinistryWage;
  final int statutoryYear;
  final int payDay; // Day of month when salary is paid (1..31, e.g. 10)
  final int? cycleStartDay; // Day when cycle begins. If null, automatically day after payDay
  final bool usePayCycle; // true = pay cycle (e.g. 11th - 10th), false = calendar month (1st - 31st)

  const SalaryConfig({
    this.type = SalaryType.hourly,
    this.baseRate = 10320,
    this.otHourlyRate = 15480,
    this.lateDeductionPerHour = 10320,
    this.krwToKhrRate = 3.00,
    this.krwToUsdRate = 0.00074,
    this.autoMinistryWage = true,
    this.statutoryYear = 2026,
    this.payDay = 10,
    this.cycleStartDay,
    this.usePayCycle = true,
  });

  /// The day the cycle begins.
  /// If payDay is 10 and cycleStartDay is null, the day after payday is 11.
  /// On this day, work hours reset and count anew for the next cycle.
  int get effectiveCycleStartDay {
    if (cycleStartDay != null && cycleStartDay! >= 1 && cycleStartDay! <= 31) {
      return cycleStartDay!;
    }
    return payDay >= 31 ? 1 : payDay + 1;
  }

  static int clampDay(int year, int month, int day) {
    final daysInMonth = DateTime(year, month + 1, 0).day;
    return day.clamp(1, daysInMonth);
  }

  /// Start date of pay cycle for target (year, month).
  /// For example, if target is Nov 2026, payDay is 10, startDay is 11:
  /// Start Date = Oct 11, 2026 00:00:00
  DateTime getCycleStartDate(int year, int month) {
    final startDay = effectiveCycleStartDay;
    if (startDay <= payDay) {
      final d = clampDay(year, month, startDay);
      return DateTime(year, month, d, 0, 0, 0);
    } else {
      final prevMonthDate = DateTime(year, month - 1, 1);
      final d = clampDay(prevMonthDate.year, prevMonthDate.month, startDay);
      return DateTime(prevMonthDate.year, prevMonthDate.month, d, 0, 0, 0);
    }
  }

  /// End date of pay cycle (Pay Day) for target (year, month).
  /// For example, if target is Nov 2026, payDay is 10:
  /// End Date = Nov 10, 2026 23:59:59
  DateTime getCycleEndDate(int year, int month) {
    final d = clampDay(year, month, payDay);
    return DateTime(year, month, d, 23, 59, 59);
  }

  /// Checks if a date is payday
  bool isPayDay(DateTime d) {
    final endDay = clampDay(d.year, d.month, payDay);
    return d.day == endDay;
  }

  /// Checks if a date is the cycle reset day (day after payday)
  bool isCycleResetDay(DateTime d) {
    final startDay = effectiveCycleStartDay;
    final clamped = clampDay(d.year, d.month, startDay);
    return d.day == clamped;
  }

  /// Checks if a date belongs to the target cycle
  bool isInCycle(DateTime date, int targetYear, int targetMonth) {
    if (!usePayCycle) {
      return date.year == targetYear && date.month == targetMonth;
    }
    final start = getCycleStartDate(targetYear, targetMonth);
    final end = getCycleEndDate(targetYear, targetMonth);
    final d = DateTime(date.year, date.month, date.day);
    final s = DateTime(start.year, start.month, start.day);
    final e = DateTime(end.year, end.month, end.day);
    return !d.isBefore(s) && !d.isAfter(e);
  }

  double getEffectiveBaseRate([int? forYear]) {
    if (autoMinistryWage && type == SalaryType.hourly) {
      return KoreaMinimumWageService.getHourlyRate(forYear ?? statutoryYear);
    }
    return baseRate;
  }

  double getEffectiveOtRate([int? forYear]) {
    if (autoMinistryWage) {
      return KoreaMinimumWageService.getOtHourlyRate(forYear ?? statutoryYear);
    }
    return otHourlyRate;
  }

  SalaryConfig copyWith({
    SalaryType? type,
    double? baseRate,
    double? otHourlyRate,
    double? lateDeductionPerHour,
    double? krwToKhrRate,
    double? krwToUsdRate,
    bool? autoMinistryWage,
    int? statutoryYear,
    int? payDay,
    int? cycleStartDay,
    bool? usePayCycle,
  }) {
    return SalaryConfig(
      type: type ?? this.type,
      baseRate: baseRate ?? this.baseRate,
      otHourlyRate: otHourlyRate ?? this.otHourlyRate,
      lateDeductionPerHour: lateDeductionPerHour ?? this.lateDeductionPerHour,
      krwToKhrRate: krwToKhrRate ?? this.krwToKhrRate,
      krwToUsdRate: krwToUsdRate ?? this.krwToUsdRate,
      autoMinistryWage: autoMinistryWage ?? this.autoMinistryWage,
      statutoryYear: statutoryYear ?? this.statutoryYear,
      payDay: payDay ?? this.payDay,
      cycleStartDay: cycleStartDay ?? this.cycleStartDay,
      usePayCycle: usePayCycle ?? this.usePayCycle,
    );
  }

  Map<String, dynamic> toJson() => {
        'type': type.name,
        'baseRate': baseRate,
        'otHourlyRate': otHourlyRate,
        'lateDeductionPerHour': lateDeductionPerHour,
        'krwToKhrRate': krwToKhrRate,
        'krwToUsdRate': krwToUsdRate,
        'autoMinistryWage': autoMinistryWage,
        'statutoryYear': statutoryYear,
        'payDay': payDay,
        'cycleStartDay': cycleStartDay,
        'usePayCycle': usePayCycle,
      };

  factory SalaryConfig.fromJson(Map<String, dynamic> json) {
    final typeStr = json['type']?.toString() ?? 'hourly';
    final type = SalaryType.values.firstWhere(
      (e) => e.name == typeStr,
      orElse: () => SalaryType.hourly,
    );
    return SalaryConfig(
      type: type,
      baseRate: (json['baseRate'] as num?)?.toDouble() ?? 10320,
      otHourlyRate: (json['otHourlyRate'] as num?)?.toDouble() ?? 15480,
      lateDeductionPerHour:
          (json['lateDeductionPerHour'] as num?)?.toDouble() ?? 10320,
      krwToKhrRate: (json['krwToKhrRate'] as num?)?.toDouble() ?? 3.00,
      krwToUsdRate: (json['krwToUsdRate'] as num?)?.toDouble() ?? 0.00074,
      autoMinistryWage: json['autoMinistryWage'] as bool? ?? true,
      statutoryYear: (json['statutoryYear'] as num?)?.toInt() ?? 2026,
      payDay: (json['payDay'] as num?)?.toInt() ?? 10,
      cycleStartDay: (json['cycleStartDay'] as num?)?.toInt(),
      usePayCycle: json['usePayCycle'] as bool? ?? true,
    );
  }
}

class PayrollCalculation {
  final int workDays;
  final int paidLeaveDays;
  final int absentDays;
  final int restDays;
  final int totalRegularMinutes;
  final int totalOtMinutes;
  final int totalLateMinutes;
  final double basePayWon;
  final double otPayWon;
  final double deductionsWon;
  final double netPayWon;
  final double netPayKhr;
  final double netPayUsd;
  final double effectiveHourlyRate;
  final double effectiveOtRate;

  const PayrollCalculation({
    required this.workDays,
    required this.paidLeaveDays,
    required this.absentDays,
    required this.restDays,
    required this.totalRegularMinutes,
    required this.totalOtMinutes,
    required this.totalLateMinutes,
    required this.basePayWon,
    required this.otPayWon,
    required this.deductionsWon,
    required this.netPayWon,
    required this.netPayKhr,
    required this.netPayUsd,
    required this.effectiveHourlyRate,
    required this.effectiveOtRate,
  });

  static String _fmtInt(num v) {
    return v.round().toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (m) => '${m[1]},',
        );
  }

  String get formattedBaseWon => '${_fmtInt(basePayWon)} ₩';
  String get formattedOtWon => '${_fmtInt(otPayWon)} ₩';
  String get formattedDeductionsWon => '${_fmtInt(deductionsWon)} ₩';
  String get formattedNetWon => '${_fmtInt(netPayWon)} ₩';
  String get formattedNetKhr => '${_fmtInt(netPayKhr)} ៛';
  String get formattedNetUsd => '\$${netPayUsd.toStringAsFixed(2)}';
  String get formattedHourly => '${_fmtInt(effectiveHourlyRate)} ₩';
  String get formattedOt => '${_fmtInt(effectiveOtRate)} ₩';

  String get formattedRegularTime {
    final h = totalRegularMinutes ~/ 60;
    final m = totalRegularMinutes % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }

  String get formattedOtTime {
    final h = totalOtMinutes ~/ 60;
    final m = totalOtMinutes % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }

  String get formattedTotalTime {
    final total = totalRegularMinutes + totalOtMinutes;
    final h = total ~/ 60;
    final m = total % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }

  static PayrollCalculation calculate(
    List<WorkLog> logs,
    SalaryConfig config, {
    int? targetYear,
  }) {
    int workDays = 0;
    int paidLeaveDays = 0;
    int absentDays = 0;
    int restDays = 0;
    int regMins = 0;
    int otMins = 0;
    int lateMins = 0;

    for (final log in logs) {
      switch (log.status) {
        case WorkStatus.present:
        case WorkStatus.overtime:
          workDays++;
          regMins += log.regularMinutesTotal;
          otMins += log.otMinutesTotal;
          lateMins += log.lateMinutes;
          break;
        case WorkStatus.leavePaid:
          paidLeaveDays++;
          regMins += log.regularMinutesTotal > 0 ? log.regularMinutesTotal : 480;
          break;
        case WorkStatus.absentUnpaid:
          absentDays++;
          break;
        case WorkStatus.restDay:
          restDays++;
          if (log.otMinutesTotal > 0) {
            workDays++;
            otMins += log.otMinutesTotal;
          }
          break;
      }
    }

    final effBase = config.getEffectiveBaseRate(targetYear);
    final effOt = config.getEffectiveOtRate(targetYear);

    double basePay = 0;
    if (config.type == SalaryType.hourly) {
      basePay = (regMins / 60.0) * effBase;
    } else if (config.type == SalaryType.daily) {
      basePay = (workDays + paidLeaveDays) * effBase;
    } else {
      basePay = effBase;
    }

    final otPay = (otMins / 60.0) * effOt;
    final lateDeduction = (lateMins / 60.0) * config.lateDeductionPerHour;
    final absentDeduction = config.type == SalaryType.monthly
        ? absentDays * (effBase / 26.0)
        : 0.0;
    final deductions = lateDeduction + absentDeduction;

    final netWon = (basePay + otPay - deductions).clamp(0.0, double.infinity);
    final netKhr = netWon * config.krwToKhrRate;
    final netUsd = netWon * config.krwToUsdRate;

    return PayrollCalculation(
      workDays: workDays,
      paidLeaveDays: paidLeaveDays,
      absentDays: absentDays,
      restDays: restDays,
      totalRegularMinutes: regMins,
      totalOtMinutes: otMins,
      totalLateMinutes: lateMins,
      basePayWon: basePay,
      otPayWon: otPay,
      deductionsWon: deductions,
      netPayWon: netWon,
      netPayKhr: netKhr,
      netPayUsd: netUsd,
      effectiveHourlyRate:
          config.type == SalaryType.hourly ? effBase : (effBase / 209.0),
      effectiveOtRate: effOt,
    );
  }
}
