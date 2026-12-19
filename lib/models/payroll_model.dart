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

class AppCurrency {
  static const List<String> supported = ['KRW', 'USD', 'KHR', 'THB'];

  static String symbol(String code) {
    switch (code.toUpperCase()) {
      case 'USD':
        return '\$';
      case 'KHR':
        return '៛';
      case 'THB':
        return '฿';
      case 'KRW':
      default:
        return '₩';
    }
  }

  static String flag(String code) {
    switch (code.toUpperCase()) {
      case 'USD':
        return '🇺🇸';
      case 'KHR':
        return '🇰🇭';
      case 'THB':
        return '🇹🇭';
      case 'KRW':
      default:
        return '🇰🇷';
    }
  }

  static String format(double amount, String code) {
    final c = code.toUpperCase();
    if (c == 'USD') {
      final abs = amount.abs();
      final prefix = amount < 0 ? '-' : '';
      return '$prefix\$${abs.toStringAsFixed(2)}';
    }
    final rounded = amount.round();
    final absStr = rounded.abs().toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (m) => '${m[1]},',
        );
    final prefix = rounded < 0 ? '-' : '';
    return '$prefix$absStr ${symbol(c)}';
  }
}

class MoneyEntry {
  final double amount;
  final String currency; // 'KRW', 'USD', 'KHR', 'THB'
  final String label;

  const MoneyEntry({
    required this.amount,
    this.currency = 'KRW',
    this.label = '',
  });

  String get formatted => AppCurrency.format(amount, currency);

  MoneyEntry copyWith({double? amount, String? currency, String? label}) {
    return MoneyEntry(
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      label: label ?? this.label,
    );
  }

  Map<String, dynamic> toJson() => {
        'amount': amount,
        'currency': currency,
        'label': label,
      };

  factory MoneyEntry.fromJson(Map<String, dynamic> json) {
    return MoneyEntry(
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      currency: json['currency']?.toString().toUpperCase() ?? 'KRW',
      label: json['label']?.toString() ?? '',
    );
  }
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
  final List<MoneyEntry> customPayEntries;
  final bool overrideCalculatedPay;

  const WorkLog({
    required this.date,
    this.status = WorkStatus.present,
    this.regularHours = 8.0,
    this.otHours = 0.0,
    this.lateMinutes = 0,
    this.checkIn = '08:00',
    this.checkOut = '17:00',
    this.note = '',
    this.customPayEntries = const [],
    this.overrideCalculatedPay = false,
  });

  int get regularMinutesTotal => (regularHours * 60).round();
  int get otMinutesTotal => (otHours * 60).round();

  int get regularHoursPart => regularMinutesTotal ~/ 60;
  int get regularMinutesPart => regularMinutesTotal % 60;

  int get otHoursPart => otMinutesTotal ~/ 60;
  int get otMinutesPart => otMinutesTotal % 60;

  bool get hasCustomPay => customPayEntries.isNotEmpty;

  double totalCustomPayWon(SalaryConfig config) {
    double sum = 0;
    for (final entry in customPayEntries) {
      sum += config.toKrw(entry.amount, entry.currency);
    }
    return sum;
  }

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
        'customPayEntries': customPayEntries.map((e) => e.toJson()).toList(),
        'overrideCalculatedPay': overrideCalculatedPay,
      };

  factory WorkLog.fromJson(Map<String, dynamic> json) {
    final statusStr = json['status']?.toString() ?? 'present';
    final status = WorkStatus.values.firstWhere(
      (e) => e.name == statusStr,
      orElse: () => WorkStatus.present,
    );
    final rawEntries = json['customPayEntries'] as List<dynamic>?;
    final entries = rawEntries != null
        ? rawEntries
            .whereType<Map<String, dynamic>>()
            .map((e) => MoneyEntry.fromJson(e))
            .toList()
        : <MoneyEntry>[];

    return WorkLog(
      date: DateTime.tryParse(json['date']?.toString() ?? '') ?? DateTime.now(),
      status: status,
      regularHours: (json['regularHours'] as num?)?.toDouble() ?? 8.0,
      otHours: (json['otHours'] as num?)?.toDouble() ?? 0.0,
      lateMinutes: (json['lateMinutes'] as num?)?.toInt() ?? 0,
      checkIn: json['checkIn']?.toString(),
      checkOut: json['checkOut']?.toString(),
      note: json['note']?.toString() ?? '',
      customPayEntries: entries,
      overrideCalculatedPay: json['overrideCalculatedPay'] as bool? ?? false,
    );
  }
}

class SalaryConfig {
  final SalaryType type;
  final String salaryCurrency; // 'KRW', 'USD', 'KHR', 'THB'
  final double baseRate;
  final double otHourlyRate;
  final double lateDeductionPerHour;
  final double krwToKhrRate;
  final double krwToUsdRate;
  final double krwToThbRate;
  final bool autoMinistryWage;
  final int statutoryYear;
  final int payDay; // Day of month when salary is paid (1..31, e.g. 10)
  final int? cycleStartDay; // Day when cycle begins. If null, automatically day after payDay
  final bool usePayCycle; // true = pay cycle (e.g. 11th - 10th), false = calendar month (1st - 31st)
  final List<MoneyEntry> extraSalaryEntries; // Fixed monthly bonuses/allowances in multiple currencies

  const SalaryConfig({
    this.type = SalaryType.hourly,
    this.salaryCurrency = 'KRW',
    this.baseRate = 10320,
    this.otHourlyRate = 15480,
    this.lateDeductionPerHour = 10320,
    this.krwToKhrRate = 3.00,
    this.krwToUsdRate = 0.00074,
    this.krwToThbRate = 0.025,
    this.autoMinistryWage = true,
    this.statutoryYear = 2026,
    this.payDay = 10,
    this.cycleStartDay,
    this.usePayCycle = true,
    this.extraSalaryEntries = const [],
  });

  /// Convert any amount in [currencyCode] ('KRW', 'USD', 'KHR', 'THB') to KRW.
  double toKrw(double amount, String currencyCode) {
    switch (currencyCode.toUpperCase()) {
      case 'USD':
        return krwToUsdRate > 0 ? amount / krwToUsdRate : amount * 1350.0;
      case 'KHR':
        return krwToKhrRate > 0 ? amount / krwToKhrRate : amount / 3.0;
      case 'THB':
        return krwToThbRate > 0 ? amount / krwToThbRate : amount * 40.0;
      case 'KRW':
      default:
        return amount;
    }
  }

  /// Convert a KRW amount to [currencyCode] ('KRW', 'USD', 'KHR', 'THB').
  double fromKrw(double krwAmount, String currencyCode) {
    switch (currencyCode.toUpperCase()) {
      case 'USD':
        return krwAmount * krwToUsdRate;
      case 'KHR':
        return krwAmount * krwToKhrRate;
      case 'THB':
        return krwAmount * krwToThbRate;
      case 'KRW':
      default:
        return krwAmount;
    }
  }

  double get totalExtraSalaryWon {
    double sum = 0;
    for (final entry in extraSalaryEntries) {
      sum += toKrw(entry.amount, entry.currency);
    }
    return sum;
  }

  /// The day the cycle begins.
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

  DateTime getCycleEndDate(int year, int month) {
    final d = clampDay(year, month, payDay);
    return DateTime(year, month, d, 23, 59, 59);
  }

  bool isPayDay(DateTime d) {
    final endDay = clampDay(d.year, d.month, payDay);
    return d.day == endDay;
  }

  bool isCycleResetDay(DateTime d) {
    final startDay = effectiveCycleStartDay;
    final clamped = clampDay(d.year, d.month, startDay);
    return d.day == clamped;
  }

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

  /// Effective base rate in KRW (automatically converted from [salaryCurrency] if custom)
  double getEffectiveBaseRate([int? forYear]) {
    if (autoMinistryWage && type == SalaryType.hourly) {
      return KoreaMinimumWageService.getHourlyRate(forYear ?? statutoryYear);
    }
    return toKrw(baseRate, salaryCurrency);
  }

  /// Effective OT hourly rate in KRW (automatically converted from [salaryCurrency] if custom)
  double getEffectiveOtRate([int? forYear]) {
    if (autoMinistryWage && type == SalaryType.hourly) {
      return KoreaMinimumWageService.getOtHourlyRate(forYear ?? statutoryYear);
    }
    return toKrw(otHourlyRate, salaryCurrency);
  }

  double getEffectiveLateDeductionPerHour([int? forYear]) {
    if (autoMinistryWage && type == SalaryType.hourly) {
      return KoreaMinimumWageService.getHourlyRate(forYear ?? statutoryYear);
    }
    if (type == SalaryType.hourly) {
      return toKrw(baseRate, salaryCurrency);
    }
    if (type == SalaryType.daily) {
      return toKrw(baseRate, salaryCurrency) / 8.0;
    }
    return toKrw(baseRate, salaryCurrency) / 209.0;
  }

  SalaryConfig copyWith({
    SalaryType? type,
    String? salaryCurrency,
    double? baseRate,
    double? otHourlyRate,
    double? lateDeductionPerHour,
    double? krwToKhrRate,
    double? krwToUsdRate,
    double? krwToThbRate,
    bool? autoMinistryWage,
    int? statutoryYear,
    int? payDay,
    int? cycleStartDay,
    bool clearCycleStartDay = false,
    bool? usePayCycle,
    List<MoneyEntry>? extraSalaryEntries,
  }) {
    return SalaryConfig(
      type: type ?? this.type,
      salaryCurrency: salaryCurrency ?? this.salaryCurrency,
      baseRate: baseRate ?? this.baseRate,
      otHourlyRate: otHourlyRate ?? this.otHourlyRate,
      lateDeductionPerHour: lateDeductionPerHour ?? this.lateDeductionPerHour,
      krwToKhrRate: krwToKhrRate ?? this.krwToKhrRate,
      krwToUsdRate: krwToUsdRate ?? this.krwToUsdRate,
      krwToThbRate: krwToThbRate ?? this.krwToThbRate,
      autoMinistryWage: autoMinistryWage ?? this.autoMinistryWage,
      statutoryYear: statutoryYear ?? this.statutoryYear,
      payDay: payDay ?? this.payDay,
      cycleStartDay:
          clearCycleStartDay ? null : (cycleStartDay ?? this.cycleStartDay),
      usePayCycle: usePayCycle ?? this.usePayCycle,
      extraSalaryEntries: extraSalaryEntries ?? this.extraSalaryEntries,
    );
  }

  Map<String, dynamic> toJson() => {
        'type': type.name,
        'salaryCurrency': salaryCurrency,
        'baseRate': baseRate,
        'otHourlyRate': otHourlyRate,
        'lateDeductionPerHour': lateDeductionPerHour,
        'krwToKhrRate': krwToKhrRate,
        'krwToUsdRate': krwToUsdRate,
        'krwToThbRate': krwToThbRate,
        'autoMinistryWage': autoMinistryWage,
        'statutoryYear': statutoryYear,
        'payDay': payDay,
        'cycleStartDay': cycleStartDay,
        'usePayCycle': usePayCycle,
        'extraSalaryEntries':
            extraSalaryEntries.map((e) => e.toJson()).toList(),
      };

  factory SalaryConfig.fromJson(Map<String, dynamic> json) {
    final typeStr = json['type']?.toString() ?? 'hourly';
    final type = SalaryType.values.firstWhere(
      (e) => e.name == typeStr,
      orElse: () => SalaryType.hourly,
    );
    final rawExtras = json['extraSalaryEntries'] as List<dynamic>?;
    final extras = rawExtras != null
        ? rawExtras
            .whereType<Map<String, dynamic>>()
            .map((e) => MoneyEntry.fromJson(e))
            .toList()
        : <MoneyEntry>[];

    return SalaryConfig(
      type: type,
      salaryCurrency: json['salaryCurrency']?.toString().toUpperCase() ?? 'KRW',
      baseRate: (json['baseRate'] as num?)?.toDouble() ?? 10320,
      otHourlyRate: (json['otHourlyRate'] as num?)?.toDouble() ?? 15480,
      lateDeductionPerHour:
          (json['lateDeductionPerHour'] as num?)?.toDouble() ?? 10320,
      krwToKhrRate: (json['krwToKhrRate'] as num?)?.toDouble() ?? 3.00,
      krwToUsdRate: (json['krwToUsdRate'] as num?)?.toDouble() ?? 0.00074,
      krwToThbRate: (json['krwToThbRate'] as num?)?.toDouble() ?? 0.025,
      autoMinistryWage: json['autoMinistryWage'] as bool? ?? true,
      statutoryYear: (json['statutoryYear'] as num?)?.toInt() ?? 2026,
      payDay: (json['payDay'] as num?)?.toInt() ?? 10,
      cycleStartDay: (json['cycleStartDay'] as num?)?.toInt(),
      usePayCycle: json['usePayCycle'] as bool? ?? true,
      extraSalaryEntries: extras,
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
  final double dailyBonusWon;
  final double monthlyExtrasWon;
  final double deductionsWon;
  final double netPayWon;
  final double netPayKhr;
  final double netPayUsd;
  final double netPayThb;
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
    this.dailyBonusWon = 0,
    this.monthlyExtrasWon = 0,
    required this.deductionsWon,
    required this.netPayWon,
    required this.netPayKhr,
    required this.netPayUsd,
    this.netPayThb = 0,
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
  String get formattedExtrasWon =>
      '${_fmtInt(dailyBonusWon + monthlyExtrasWon)} ₩';
  String get formattedDeductionsWon => '${_fmtInt(deductionsWon)} ₩';
  String get formattedNetWon => '${_fmtInt(netPayWon)} ₩';
  String get formattedNetKhr => '${_fmtInt(netPayKhr)} ៛';
  String get formattedNetUsd => '\$${netPayUsd.toStringAsFixed(2)}';
  String get formattedNetThb => '${_fmtInt(netPayThb)} ฿';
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

    final effBase = config.getEffectiveBaseRate(targetYear);
    final effOt = config.getEffectiveOtRate(targetYear);
    final latePerHour = config.getEffectiveLateDeductionPerHour(targetYear);

    double formulaBasePay = 0;
    double formulaOtPay = 0;
    double dailyBonus = 0;

    for (final log in logs) {
      final isOverridden =
          log.overrideCalculatedPay && log.customPayEntries.isNotEmpty;
      final customWon = log.totalCustomPayWon(config);

      switch (log.status) {
        case WorkStatus.present:
        case WorkStatus.overtime:
          workDays++;
          regMins += log.regularMinutesTotal;
          otMins += log.otMinutesTotal;
          lateMins += log.lateMinutes;
          if (isOverridden) {
            formulaBasePay += customWon;
          } else {
            if (config.type == SalaryType.hourly) {
              formulaBasePay += (log.regularMinutesTotal / 60.0) * effBase;
            } else if (config.type == SalaryType.daily) {
              formulaBasePay += effBase;
            }
            formulaOtPay += (log.otMinutesTotal / 60.0) * effOt;
            dailyBonus += customWon;
          }
          break;
        case WorkStatus.leavePaid:
          paidLeaveDays++;
          final dayMins =
              log.regularMinutesTotal > 0 ? log.regularMinutesTotal : 480;
          regMins += dayMins;
          if (isOverridden) {
            formulaBasePay += customWon;
          } else {
            if (config.type == SalaryType.hourly) {
              formulaBasePay += (dayMins / 60.0) * effBase;
            } else if (config.type == SalaryType.daily) {
              formulaBasePay += effBase;
            }
            dailyBonus += customWon;
          }
          break;
        case WorkStatus.absentUnpaid:
          absentDays++;
          if (customWon > 0) dailyBonus += customWon;
          break;
        case WorkStatus.restDay:
          restDays++;
          if (log.otMinutesTotal > 0 || customWon > 0) {
            if (log.otMinutesTotal > 0) {
              workDays++;
              otMins += log.otMinutesTotal;
            }
            if (isOverridden) {
              formulaBasePay += customWon;
            } else {
              formulaOtPay += (log.otMinutesTotal / 60.0) * effOt;
              dailyBonus += customWon;
            }
          }
          break;
      }
    }

    if (config.type == SalaryType.monthly) {
      formulaBasePay = effBase;
    }

    final monthlyExtras = config.totalExtraSalaryWon;
    final lateDeduction = (lateMins / 60.0) * latePerHour;
    final absentDeduction = config.type == SalaryType.monthly
        ? absentDays * (effBase / 26.0)
        : 0.0;
    final deductions = lateDeduction + absentDeduction;

    final netWon = (formulaBasePay +
            formulaOtPay +
            dailyBonus +
            monthlyExtras -
            deductions)
        .clamp(0.0, double.infinity);
    final netKhr = netWon * config.krwToKhrRate;
    final netUsd = netWon * config.krwToUsdRate;
    final netThb = netWon * config.krwToThbRate;

    double effHourly = effBase;
    if (config.type == SalaryType.daily) {
      effHourly = effBase / 8.0;
    } else if (config.type == SalaryType.monthly) {
      effHourly = effBase / 209.0;
    }

    return PayrollCalculation(
      workDays: workDays,
      paidLeaveDays: paidLeaveDays,
      absentDays: absentDays,
      restDays: restDays,
      totalRegularMinutes: regMins,
      totalOtMinutes: otMins,
      totalLateMinutes: lateMins,
      basePayWon: formulaBasePay,
      otPayWon: formulaOtPay,
      dailyBonusWon: dailyBonus,
      monthlyExtrasWon: monthlyExtras,
      deductionsWon: deductions,
      netPayWon: netWon,
      netPayKhr: netKhr,
      netPayUsd: netUsd,
      netPayThb: netThb,
      effectiveHourlyRate: effHourly,
      effectiveOtRate: effOt,
    );
  }
}
