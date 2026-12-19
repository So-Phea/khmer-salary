import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/payroll_model.dart';
import '../services/exchange_rate_service.dart';
import '../services/korea_minimum_wage_service.dart';
import '../services/localization_service.dart';
import '../services/storage_service.dart';
import '../widgets/payslip_modal.dart';
import 'work_log_sheet.dart';

enum WorkViewMode { calendar, list }

class PayrollScreen extends StatefulWidget {
  final SalaryConfig salaryConfig;
  final AppLanguage language;
  final ValueChanged<SalaryConfig> onUpdateConfig;
  final ValueChanged<AppLanguage>? onUpdateLanguage;

  const PayrollScreen({
    super.key,
    required this.salaryConfig,
    required this.language,
    required this.onUpdateConfig,
    this.onUpdateLanguage,
  });

  @override
  State<PayrollScreen> createState() => _PayrollScreenState();
}

class _PayrollScreenState extends State<PayrollScreen> {
  DateTime _currentMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selectedDate = DateTime.now();
  List<Employee> _employees = const [
    Employee(id: 'emp_default', name: 'ខ្ញុំ (Me)', role: ''),
  ];
  String _activeEmpId = 'emp_default';
  Map<String, WorkLog> _workLogs = {};
  WorkViewMode _viewMode = WorkViewMode.calendar;
  String _selectedCurrency = 'KRW'; // 'KRW', 'KHR', 'USD'
  int _weekStartDay = 1; // 1 = Mon, 7 = Sun, 6 = Sat
  bool _isLoadingRate = false;
  String _lastRateUpdated = '';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final emps = await StorageService.loadEmployees();
    final activeId = await StorageService.loadActiveEmployeeId();
    final validId =
        emps.any((e) => e.id == activeId) ? activeId : emps.first.id;
    final logs = await StorageService.loadEmployeeWorkLogs(validId);
    final weekStart = await StorageService.loadWeekStartDay();
    final cachedRates = await ExchangeRateService.getCachedRates();

    if (mounted) {
      setState(() {
        _employees = emps;
        _activeEmpId = validId;
        _workLogs = logs;
        _weekStartDay = weekStart;
        _lastRateUpdated = cachedRates.lastUpdated;
      });
    }

    // Auto-fetch fresh rates in background
    _fetchLiveRates(silent: true);
  }

  Employee get _activeEmployee => _employees.firstWhere(
        (e) => e.id == _activeEmpId,
        orElse: () => _employees.first,
      );

  String _tr(String key, [Map<String, String>? params]) =>
      LocalizationService.tr(widget.language, key, params);

  void _showLanguagePickerModal() {
    showDialog(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(
          _tr('language_setting'),
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        children: AppLanguage.values.map((lang) {
          final isSelected = widget.language == lang;
          return ListTile(
            leading: Text(lang.flag, style: const TextStyle(fontSize: 22)),
            title: Text(
              lang.label,
              style: TextStyle(
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                color: isSelected ? const Color(0xFF2563EB) : null,
              ),
            ),
            trailing: isSelected
                ? const Icon(Icons.check_circle_rounded, color: Color(0xFF2563EB))
                : null,
            onTap: () {
              Navigator.pop(ctx);
              widget.onUpdateLanguage?.call(lang);
            },
          );
        }).toList(),
      ),
    );
  }

  String _formatDateKey(DateTime d) {
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  List<WorkLog> get _monthLogs {
    if (!widget.salaryConfig.usePayCycle) {
      return _workLogs.values
          .where((l) =>
              l.date.year == _currentMonth.year &&
              l.date.month == _currentMonth.month)
          .toList()
        ..sort((a, b) => a.date.compareTo(b.date));
    }
    final start = widget.salaryConfig.getCycleStartDate(
      _currentMonth.year,
      _currentMonth.month,
    );
    final end = widget.salaryConfig.getCycleEndDate(
      _currentMonth.year,
      _currentMonth.month,
    );
    return _workLogs.values.where((l) {
      final d = DateTime(l.date.year, l.date.month, l.date.day);
      final s = DateTime(start.year, start.month, start.day);
      final e = DateTime(end.year, end.month, end.day);
      return !d.isBefore(s) && !d.isAfter(e);
    }).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
  }

  PayrollCalculation _calculatePayroll() {
    return PayrollCalculation.calculate(
      _monthLogs,
      widget.salaryConfig,
      targetYear: _currentMonth.year,
    );
  }

  void _changeMonth(int delta) {
    HapticFeedback.selectionClick();
    setState(() {
      _currentMonth =
          DateTime(_currentMonth.year, _currentMonth.month + delta, 1);
      _selectedDate = DateTime(_currentMonth.year, _currentMonth.month, 1);
    });
  }

  Future<void> _switchEmployee(String empId) async {
    HapticFeedback.selectionClick();
    await StorageService.saveActiveEmployeeId(empId);
    final logs = await StorageService.loadEmployeeWorkLogs(empId);
    if (mounted) {
      setState(() {
        _activeEmpId = empId;
        _workLogs = logs;
      });
    }
  }

  Future<void> _onSaveWorkLog(WorkLog log) async {
    final key = _formatDateKey(log.date);
    final updated = Map<String, WorkLog>.from(_workLogs)..[key] = log;
    setState(() {
      _workLogs = updated;
      _selectedDate = log.date;
    });
    await StorageService.saveEmployeeWorkLogs(_activeEmpId, updated);
  }

  Future<void> _onDeleteWorkLog(DateTime date) async {
    final key = _formatDateKey(date);
    final updated = Map<String, WorkLog>.from(_workLogs)..remove(key);
    setState(() {
      _workLogs = updated;
    });
    await StorageService.saveEmployeeWorkLogs(_activeEmpId, updated);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_tr('deleted_success')),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _confirmDeleteDay(DateTime date) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.delete_outline_rounded, color: Color(0xFFDC2626)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${_tr('btn_delete')} (${date.month}/${date.day})',
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: Text(_tr('confirm_delete_day')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_tr('btn_cancel')),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              _onDeleteWorkLog(date);
            },
            icon: const Icon(Icons.delete_forever_rounded, size: 18),
            label: Text(_tr('btn_delete')),
          ),
        ],
      ),
    );
  }

  void _openWorkLogSheet(DateTime date) {
    setState(() => _selectedDate = date);
    final key = _formatDateKey(date);
    final existing = _workLogs[key];
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => WorkLogSheet(
        date: date,
        existingLog: existing,
        config: widget.salaryConfig,
        language: widget.language,
        onSave: _onSaveWorkLog,
        onDelete: existing != null ? () => _onDeleteWorkLog(date) : null,
      ),
    );
  }

  void _showPayslipModal(PayrollCalculation calc) {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PayslipModal(
        calculation: calc,
        config: widget.salaryConfig,
        month: _currentMonth,
        employeeName: _activeEmployee.name,
        employeeRole: _activeEmployee.role,
        language: widget.language,
      ),
    );
  }

  Future<void> _fetchLiveRates({bool silent = false}) async {
    if (!silent) setState(() => _isLoadingRate = true);
    final res = await ExchangeRateService.fetchLiveRates();
    final newConfig = widget.salaryConfig.copyWith(
      krwToKhrRate: res.krwToKhr,
      krwToUsdRate: res.krwToUsd,
      krwToThbRate: res.krwToThb,
    );
    widget.onUpdateConfig(newConfig);
    if (mounted) {
      setState(() {
        _isLoadingRate = false;
        _lastRateUpdated = res.lastUpdated;
      });
      if (!silent) {
        final tenK = (res.krwToKhr * 10000).round();
        final oneUsd = res.krwToUsd > 0 ? (1.0 / res.krwToUsd).round() : 1325;
        String rateSummary;
        if (widget.language == AppLanguage.korean) {
          rateSummary = '1만 원 ≈ $tenK 리엘 • \$1 ≈ $oneUsd 원';
        } else if (widget.language == AppLanguage.english) {
          rateSummary = '10,000 KRW ≈ $tenK KHR • \$1 ≈ $oneUsd KRW';
        } else {
          rateSummary = '1 ម៉ឺនវ៉ុន ≈ $tenK ៛ • \$1 ≈ $oneUsd ₩';
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFF059669),
            content: Text(
              '${_tr('exchange_rate_updated')}\n$rateSummary',
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
        );
      }
    }
  }

  String _monthTitle() {
    const khMonths = [
      'មករា',
      'កុម្ភៈ',
      'មីនា',
      'មេសា',
      'ឧសភា',
      'មិថុនា',
      'កក្កដា',
      'សីហា',
      'កញ្ញា',
      'តុលា',
      'វិច្ឆិកា',
      'ធ្នូ'
    ];
    final m = _currentMonth.month;
    final y = _currentMonth.year;
    if (widget.language == AppLanguage.khmer) {
      return 'ខែ${khMonths[m - 1]} $y';
    } else if (widget.language == AppLanguage.korean) {
      return '$y년 $m월';
    }
    const enMonths = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December'
    ];
    return '${enMonths[m - 1]} $y';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final calc = _calculatePayroll();

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF0B1120) : const Color(0xFFF1F5F9),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // 1. Top App Bar with Month Selector & Quick Actions
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(11),
                        image: const DecorationImage(
                          image: AssetImage('assets/images/logo.jpg'),
                          fit: BoxFit.cover,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color:
                                const Color(0xFF1D4ED8).withValues(alpha: 0.25),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _tr('app_name_display'),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            _tr('payroll_title'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark
                                  ? Colors.white60
                                  : const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Month Navigation Pill
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4, vertical: 2),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E293B) : Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isDark
                              ? Colors.white12
                              : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InkWell(
                            onTap: () => _changeMonth(-1),
                            borderRadius: BorderRadius.circular(16),
                            child: const Padding(
                              padding: EdgeInsets.all(6),
                              child:
                                  Icon(Icons.chevron_left_rounded, size: 20),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Text(
                              _monthTitle(),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () => _changeMonth(1),
                            borderRadius: BorderRadius.circular(16),
                            child: const Padding(
                              padding: EdgeInsets.all(6),
                              child:
                                  Icon(Icons.chevron_right_rounded, size: 20),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // 1-Tap Language Switcher
                    Container(
                      margin: const EdgeInsets.only(left: 6),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E293B) : Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: InkWell(
                        onTap: _showLanguagePickerModal,
                        borderRadius: BorderRadius.circular(18),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 5),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(widget.language.flag,
                                  style: const TextStyle(fontSize: 16)),
                              const SizedBox(width: 2),
                              Icon(
                                Icons.arrow_drop_down_rounded,
                                size: 16,
                                color: isDark ? Colors.white70 : const Color(0xFF475569),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 2. Employee Bar
            SliverToBoxAdapter(
              child: _buildEmployeeBar(isDark),
            ),

            // 3. Hero Net Salary & Quick Actions Card
            SliverToBoxAdapter(
              child: _buildCleanSummaryBar(isDark, calc),
            ),

            // 4. Live Exchange Rate & Ministry Statutory Rate Strip
            SliverToBoxAdapter(
              child: _buildLiveExchangeRateBar(isDark, calc),
            ),

            // 4.5. Pay Cycle & Payday Status Banner
            SliverToBoxAdapter(
              child: _buildPayCycleBar(isDark, calc),
            ),

            // 5. Calendar / List View Header & Controls
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    // Segmented View Switcher
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E293B) : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isDark
                              ? Colors.white10
                              : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Row(
                        children: [
                          _buildViewToggleBtn(
                            isDark: isDark,
                            mode: WorkViewMode.calendar,
                            icon: Icons.calendar_month_rounded,
                            label: _tr('view_calendar'),
                          ),
                          _buildViewToggleBtn(
                            isDark: isDark,
                            mode: WorkViewMode.list,
                            icon: Icons.format_list_bulleted_rounded,
                            label: '${_tr('view_list')} (${_monthLogs.length})',
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    // Week Start Button
                    IconButton(
                      onPressed: _showWeekStartDialog,
                      tooltip: _tr('week_start_title'),
                      style: IconButton.styleFrom(
                        backgroundColor:
                            isDark ? const Color(0xFF1E293B) : Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                      icon: const Icon(Icons.date_range_rounded, size: 19),
                    ),
                    const SizedBox(width: 6),
                    // Clear Month Labeled Button
                    OutlinedButton.icon(
                      onPressed: _confirmClearMonth,
                      style: OutlinedButton.styleFrom(
                        backgroundColor:
                            isDark ? const Color(0xFF1E293B) : Colors.white,
                        foregroundColor: const Color(0xFFDC2626),
                        side: BorderSide(
                          color: const Color(0xFFDC2626).withValues(alpha: 0.35),
                        ),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                      icon: const Icon(Icons.delete_sweep_rounded, size: 17),
                      label: Text(
                        _tr('btn_clear_month_label'),
                        style: const TextStyle(
                            fontSize: 11.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 6. Main Calendar View or List View
            SliverToBoxAdapter(
              child: _viewMode == WorkViewMode.calendar
                  ? _buildCalendarView(isDark, calc)
                  : _buildListView(isDark),
            ),

            // 7. Bottom 4 KPI Summary Cards
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 95),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _buildMiniStatPill(
                            isDark: isDark,
                            icon: Icons.calendar_today_rounded,
                            label: _tr('kpi_work_days'),
                            value: '${calc.workDays} ${_tr('days_unit')}',
                            subValue: '${_tr('paid_leave')}: ${calc.paidLeaveDays}d',
                            color: const Color(0xFF2563EB),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildMiniStatPill(
                            isDark: isDark,
                            icon: Icons.access_time_filled_rounded,
                            label: _tr('kpi_regular_hours'),
                            value: calc.formattedRegularTime,
                            subValue: calc.formattedBaseWon,
                            color: const Color(0xFF059669),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _buildMiniStatPill(
                            isDark: isDark,
                            icon: Icons.bolt_rounded,
                            label: _tr('kpi_ot_hours'),
                            value: '+${calc.formattedOtTime}',
                            subValue: '+${calc.formattedOtWon}',
                            color: const Color(0xFFD97706),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildMiniStatPill(
                            isDark: isDark,
                            icon: Icons.timer_rounded,
                            label: _tr('total_work_time'),
                            value: calc.formattedTotalTime,
                            subValue:
                                '${_tr('status_absent')}: ${calc.absentDays}d • ${_tr('late_mins')} ${calc.totalLateMinutes}m',
                            color: const Color(0xFF7C3AED),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openWorkLogSheet(_selectedDate),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        elevation: 4,
        icon: const Icon(Icons.edit_calendar_rounded, size: 20),
        label: Text(
          '${_tr('btn_record_work')} (${_selectedDate.month}/${_selectedDate.day})',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        ),
      ),
    );
  }

  Widget _buildViewToggleBtn({
    required bool isDark,
    required WorkViewMode mode,
    required IconData icon,
    required String label,
  }) {
    final active = _viewMode == mode;
    return InkWell(
      onTap: () => setState(() => _viewMode = mode),
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF2563EB) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 16,
              color: active
                  ? Colors.white
                  : (isDark ? Colors.white70 : const Color(0xFF475569)),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: active
                    ? Colors.white
                    : (isDark ? Colors.white70 : const Color(0xFF475569)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmployeeBar(bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            ..._employees.map((emp) {
              final isSelected = emp.id == _activeEmpId;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: InkWell(
                  onTap: () => _switchEmployee(emp.id),
                  onLongPress: () => _showEditEmployeeDialog(emp),
                  borderRadius: BorderRadius.circular(20),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFF1D4ED8)
                          : (isDark ? const Color(0xFF1E293B) : Colors.white),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFF1D4ED8)
                            : (isDark
                                ? Colors.white12
                                : const Color(0xFFE2E8F0)),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 10,
                          backgroundColor: isSelected
                              ? Colors.white24
                              : const Color(0xFF2563EB).withValues(alpha: 0.15),
                          child: Text(
                            emp.name.isNotEmpty
                                ? String.fromCharCode(emp.name.runes.first)
                                    .toUpperCase()
                                : 'U',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: isSelected
                                  ? Colors.white
                                  : const Color(0xFF2563EB),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          emp.name,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isSelected
                                ? Colors.white
                                : (isDark
                                    ? Colors.white
                                    : const Color(0xFF1E293B)),
                          ),
                        ),
                        if (isSelected) ...[
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: () => _showEditEmployeeDialog(emp),
                            child: const Icon(Icons.edit_outlined,
                                size: 14, color: Colors.white70),
                          ),
                          if (_employees.length > 1) ...[
                            const SizedBox(width: 6),
                            GestureDetector(
                              onTap: () => _confirmDeleteEmployee(emp),
                              child: const Icon(Icons.delete_outline_rounded,
                                  size: 15, color: Color(0xFFFCA5A5)),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
              );
            }),
            ActionChip(
              onPressed: _showAddEmployeeDialog,
              backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
              side: BorderSide(
                color: isDark ? Colors.white12 : const Color(0xFFCBD5E1),
              ),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              avatar:
                  const Icon(Icons.person_add_alt_1_rounded, size: 15, color: Color(0xFF2563EB)),
              label: Text(
                _tr('add_employee'),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white70 : const Color(0xFF334155),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCleanSummaryBar(bool isDark, PayrollCalculation calc) {
    String primaryDisplay = calc.formattedNetWon;
    if (_selectedCurrency == 'KHR') {
      primaryDisplay = calc.formattedNetKhr;
    } else if (_selectedCurrency == 'USD') {
      primaryDisplay = calc.formattedNetUsd;
    } else if (_selectedCurrency == 'THB') {
      primaryDisplay = calc.formattedNetThb;
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [
              Color(0xFF1E3A8A),
              Color(0xFF1D4ED8),
              Color(0xFF1E1B4B),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF1D4ED8).withValues(alpha: 0.32),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Label + Currency Switcher Tabs
            Row(
              children: [
                Expanded(
                  child: Text(
                    _tr('net_pay'),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildCurrencyTab('KRW', '₩'),
                      _buildCurrencyTab('KHR', '៛'),
                      _buildCurrencyTab('USD', '\$'),
                      _buildCurrencyTab('THB', '฿'),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),

            // Large Primary Net Salary Amount
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(
                    primaryDisplay,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),

            // Simultaneous Multi-Currency Remittance Pills
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (_selectedCurrency != 'KRW')
                  _buildConversionBadge('🇰🇷 KRW:', calc.formattedNetWon,
                      const Color(0xFF93C5FD)),
                if (_selectedCurrency != 'KHR')
                  _buildConversionBadge('🇰🇭 ${_tr('remit_badge')}:',
                      calc.formattedNetKhr, const Color(0xFFFDE68A)),
                if (_selectedCurrency != 'USD')
                  _buildConversionBadge(
                      '🇺🇸 USD:', calc.formattedNetUsd, const Color(0xFF6EE7B7)),
                if (_selectedCurrency != 'THB')
                  _buildConversionBadge(
                      '🇹🇭 THB:', calc.formattedNetThb, const Color(0xFFC4B5FD)),
                if ((calc.dailyBonusWon + calc.monthlyExtrasWon) > 0)
                  _buildConversionBadge(
                    '✨ ${_tr('extra_pay_badge')}:',
                    '+${calc.formattedExtrasWon}',
                    const Color(0xFFFDE68A),
                  ),
              ],
            ),

            const SizedBox(height: 14),

            // 3-Column Breakdown Strip inside Hero Card
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.2),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: Color(0xFF6EE7B7),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _tr('base_salary'),
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.8),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          calc.formattedBaseWon,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(width: 1, height: 32, color: Colors.white24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: Color(0xFFFDE68A),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _tr('ot_pay'),
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.8),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '+${calc.formattedOtWon}',
                          style: const TextStyle(
                            color: Color(0xFFFDE68A),
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(width: 1, height: 32, color: Colors.white24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                color: Color(0xFF93C5FD),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _tr('total_work_time'),
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.8),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${calc.formattedTotalTime} (${calc.workDays}d)',
                          style: const TextStyle(
                            color: Color(0xFF93C5FD),
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Action Buttons Row: Payslip | Screenshot | Wage Rate | Exchange Rate
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: FilledButton.icon(
                    onPressed: () => _showPayslipModal(calc),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFF59E0B),
                      foregroundColor: const Color(0xFF0F172A),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.receipt_long_rounded, size: 17),
                    label: Text(
                      _tr('payslip_btn'),
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: OutlinedButton.icon(
                    onPressed: () => _showScreenshotModal(calc),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white38),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.fullscreen_rounded, size: 17),
                    label: Text(
                      _tr('screenshot_mode'),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: _openSalaryConfigDialog,
                  tooltip: _tr('btn_wage_settings'),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: 0.14),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.tune_rounded, size: 19),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConversionBadge(String label, String value, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            value,
            style: TextStyle(
              color: accent,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrencyTab(String code, String label) {
    final selected = _selectedCurrency == code;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedCurrency = code);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: selected ? const Color(0xFF1E3A8A) : Colors.white70,
          ),
        ),
      ),
    );
  }

  Widget _buildLiveExchangeRateBar(bool isDark, PayrollCalculation calc) {
    final tenKRate = (widget.salaryConfig.krwToKhrRate * 10000).round();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: InkWell(
        onTap: _openExchangeRateDialog,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? Colors.white10 : const Color(0xFFE2E8F0),
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.verified_rounded,
                        size: 13, color: Color(0xFF2563EB)),
                    const SizedBox(width: 4),
                    Text(
                      'MOEL ${_currentMonth.year}: ${calc.formattedHourly}/h',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF2563EB),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.language == AppLanguage.korean
                      ? '1만 원 ≈ $tenKRate 리엘 • 잔업 ${calc.formattedOt}/h'
                      : (widget.language == AppLanguage.english
                          ? '10,000 KRW ≈ $tenKRate KHR • OT ${calc.formattedOt}/h'
                          : '1 ម៉ឺនវ៉ុន ≈ $tenKRate ៛ • OT ${calc.formattedOt}/h'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white70 : const Color(0xFF475569),
                  ),
                ),
              ),
              if (_isLoadingRate)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                GestureDetector(
                  onTap: _fetchLiveRates,
                  child: const Icon(Icons.sync_rounded,
                      size: 18, color: Color(0xFF059669)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPayCycleBar(bool isDark, PayrollCalculation calc) {
    final cfg = widget.salaryConfig;
    final start = cfg.getCycleStartDate(_currentMonth.year, _currentMonth.month);
    final end = cfg.getCycleEndDate(_currentMonth.year, _currentMonth.month);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final paydayDate = DateTime(end.year, end.month, end.day);
    final daysUntilPayday = paydayDate.difference(today).inDays;

    String countdownText;
    Color countdownColor;
    IconData countdownIcon;

    if (daysUntilPayday > 0) {
      countdownText = _tr('countdown_days_left', {'days': daysUntilPayday.toString()});
      countdownColor = const Color(0xFFF59E0B);
      countdownIcon = Icons.hourglass_top_rounded;
    } else if (daysUntilPayday == 0) {
      countdownText = _tr('countdown_today_payday');
      countdownColor = const Color(0xFF10B981);
      countdownIcon = Icons.celebration_rounded;
    } else {
      countdownText =
          '${_tr('countdown_next_cycle')} (${_tr('cycle_reset_note')} ${cfg.effectiveCycleStartDay})';
      countdownColor = const Color(0xFF2563EB);
      countdownIcon = Icons.replay_rounded;
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: cfg.usePayCycle
                ? const Color(0xFF2563EB).withValues(alpha: 0.3)
                : (isDark ? Colors.white10 : const Color(0xFFE2E8F0)),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2563EB).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.event_repeat_rounded,
                    size: 18,
                    color: Color(0xFF2563EB),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            cfg.usePayCycle
                                ? _tr('pay_cycle_title')
                                : _tr('calendar_month_title'),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF59E0B)
                                  .withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.monetization_on_rounded,
                                    size: 11, color: Color(0xFFD97706)),
                                const SizedBox(width: 3),
                                Text(
                                  '${_tr('payday_label')} ${cfg.payDay}',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFFD97706),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        cfg.usePayCycle
                            ? '${start.day}/${start.month} ➔ ${end.day}/${end.month} (${_tr('cycle_reset_note')} ${cfg.effectiveCycleStartDay})'
                            : '1 ➔ ${DateTime(_currentMonth.year, _currentMonth.month + 1, 0).day}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color:
                              isDark ? Colors.white70 : const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                // Button to customize Payday & Cycle
                InkWell(
                  onTap: _openPayCycleDialog,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2563EB).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: const Color(0xFF2563EB).withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.tune_rounded,
                            size: 14, color: Color(0xFF2563EB)),
                        const SizedBox(width: 4),
                        Text(
                          _tr('btn_set_cycle'),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF2563EB),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: countdownColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(countdownIcon, size: 14, color: countdownColor),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      countdownText,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: countdownColor,
                      ),
                    ),
                  ),
                  Text(
                    '${calc.formattedTotalTime} (${calc.workDays} ${_tr('days_unit')})',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: countdownColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCalendarView(bool isDark, PayrollCalculation calc) {
    final selectedKey = _formatDateKey(_selectedDate);
    final selectedLog = _workLogs[selectedKey];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: isDark ? Colors.white10 : const Color(0xFFE2E8F0),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                // Legend Strip
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      _buildLegendDot(
                          const Color(0xFF059669), _tr('status_present')),
                      _buildLegendDot(
                          const Color(0xFFD97706), _tr('status_ot')),
                      _buildLegendDot(
                          const Color(0xFF7C3AED), _tr('status_leave')),
                      _buildLegendDot(
                          const Color(0xFFDC2626), _tr('status_absent')),
                      _buildLegendDot(
                          const Color(0xFF64748B), _tr('status_dayoff')),
                      _buildLegendDot(
                          const Color(0xFFF59E0B), _tr('badge_payday')),
                      _buildLegendDot(
                          const Color(0xFF10B981), _tr('badge_reset')),
                    ],
                  ),
                ),
                const Divider(height: 1),
                const SizedBox(height: 8),
                _buildCalendarGrid(isDark, compact: false),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // Selected Day Detail Strip below Calendar
          InkWell(
            onTap: () => _openWorkLogSheet(_selectedDate),
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: const Color(0xFF2563EB).withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFF2563EB).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '${_selectedDate.day}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF2563EB),
                          ),
                        ),
                        Text(
                          widget.language == AppLanguage.korean
                              ? '${_selectedDate.month}월'
                              : (widget.language == AppLanguage.english
                                  ? 'M${_selectedDate.month}'
                                  : 'ខែ${_selectedDate.month}'),
                          style: const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF2563EB),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (widget.salaryConfig.isPayDay(_selectedDate))
                          Container(
                            margin: const EdgeInsets.only(bottom: 4),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF59E0B)
                                  .withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.monetization_on_rounded,
                                    size: 12, color: Color(0xFFD97706)),
                                const SizedBox(width: 4),
                                Text(
                                  _tr('payday_selected_note'),
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFFD97706),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else if (widget.salaryConfig.isCycleResetDay(_selectedDate))
                          Container(
                            margin: const EdgeInsets.only(bottom: 4),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981)
                                  .withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.replay_rounded,
                                    size: 12, color: Color(0xFF059669)),
                                const SizedBox(width: 4),
                                Text(
                                  _tr('reset_selected_note'),
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF059669),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (selectedLog == null) ...[
                          Text(
                            '${_tr('no_log_for_day')} (${_selectedDate.day})',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF1E293B),
                            ),
                          ),
                          Text(
                            _tr('tap_to_record_hint'),
                            style: TextStyle(
                              fontSize: 11.5,
                              color: isDark
                                  ? Colors.white60
                                  : const Color(0xFF64748B),
                            ),
                          ),
                        ] else ...[
                          Row(
                            children: [
                              Text(
                                _statusTitle(selectedLog.status),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: _statusColor(selectedLog.status,
                                      selectedLog.otMinutesTotal > 0),
                                ),
                              ),
                              const SizedBox(width: 8),
                              if (selectedLog.checkIn != null &&
                                  selectedLog.checkOut != null)
                                Text(
                                  '(${selectedLog.checkIn} - ${selectedLog.checkOut})',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: isDark
                                        ? Colors.white60
                                        : const Color(0xFF64748B),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${_tr('reg_work_summary')}: ${selectedLog.formattedRegularDuration} • ${_tr('ot_work_summary')}: ${selectedLog.formattedOtDuration}${selectedLog.note.isNotEmpty ? ' • ${selectedLog.note}' : ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: isDark
                                  ? Colors.white70
                                  : const Color(0xFF475569),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (selectedLog != null) ...[
                    InkWell(
                      onTap: () => _confirmDeleteDay(_selectedDate),
                      borderRadius: BorderRadius.circular(11),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDC2626).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color:
                                const Color(0xFFDC2626).withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.delete_outline_rounded,
                                size: 15, color: Color(0xFFDC2626)),
                            const SizedBox(width: 3),
                            Text(
                              _tr('btn_delete'),
                              style: const TextStyle(
                                color: Color(0xFFDC2626),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2563EB),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.edit_rounded,
                            size: 14, color: Colors.white),
                        const SizedBox(width: 4),
                        Text(
                          selectedLog == null ? _tr('btn_record_work') : _tr('btn_edit_work'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _buildCalendarGrid(bool isDark, {required bool compact}) {
    final year = _currentMonth.year;
    final month = _currentMonth.month;
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final firstDayWeekday = DateTime(year, month, 1).weekday; // 1=Mon..7=Sun

    // Weekday order based on _weekStartDay (1=Mon, 7=Sun, 6=Sat)
    late List<int> weekdayOrder;
    if (_weekStartDay == 7) {
      weekdayOrder = [7, 1, 2, 3, 4, 5, 6];
    } else if (_weekStartDay == 6) {
      weekdayOrder = [6, 7, 1, 2, 3, 4, 5];
    } else {
      weekdayOrder = [1, 2, 3, 4, 5, 6, 7];
    }

    final leadingEmpty = weekdayOrder.indexOf(firstDayWeekday);

    String weekdayShort(int wd) {
      if (widget.language == AppLanguage.korean) {
        const ko = {1: '월', 2: '화', 3: '수', 4: '목', 5: '금', 6: '토', 7: '일'};
        return ko[wd]!;
      } else if (widget.language == AppLanguage.english) {
        const en = {
          1: 'Mon',
          2: 'Tue',
          3: 'Wed',
          4: 'Thu',
          5: 'Fri',
          6: 'Sat',
          7: 'Sun'
        };
        return en[wd]!;
      }
      const km = {
        1: 'ចន្ទ',
        2: 'អង្គារ',
        3: 'ពុធ',
        4: 'ព្រហ',
        5: 'សុក្រ',
        6: 'សៅរ៍',
        7: 'អាទិត្យ'
      };
      return km[wd]!;
    }

    return Column(
      children: [
        // Weekday Header Row
        Row(
          children: weekdayOrder.map((wd) {
            Color textColor =
                isDark ? Colors.white70 : const Color(0xFF475569);
            if (wd == 7) textColor = const Color(0xFFEF4444);
            if (wd == 6) textColor = const Color(0xFF3B82F6);
            return Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    weekdayShort(wd),
                    style: TextStyle(
                      fontSize: compact ? 10.5 : 11.5,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 4),
        // Days Grid
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: leadingEmpty + daysInMonth,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisSpacing: compact ? 4 : 6,
            crossAxisSpacing: compact ? 4 : 6,
            childAspectRatio: compact ? 0.85 : 0.72,
          ),
          itemBuilder: (context, index) {
            if (index < leadingEmpty) {
              return const SizedBox.shrink();
            }
            final day = index - leadingEmpty + 1;
            final date = DateTime(year, month, day);
            final key = _formatDateKey(date);
            final log = _workLogs[key];
            return _buildCalendarCell(
              isDark: isDark,
              date: date,
              log: log,
              compact: compact,
            );
          },
        ),
      ],
    );
  }

  Widget _buildCalendarCell({
    required bool isDark,
    required DateTime date,
    required WorkLog? log,
    required bool compact,
  }) {
    final now = DateTime.now();
    final isToday = date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
    final isSelected = date.year == _selectedDate.year &&
        date.month == _selectedDate.month &&
        date.day == _selectedDate.day;

    final isPayDay = widget.salaryConfig.isPayDay(date);
    final isResetDay = widget.salaryConfig.isCycleResetDay(date);

    final hasOt = log != null && log.otMinutesTotal > 0;
    final statusColor = log != null
        ? _statusColor(log.status, hasOt)
        : (isDark ? Colors.white12 : const Color(0xFFE2E8F0));

    Color cellBg = isDark
        ? const Color(0xFF0F172A).withValues(alpha: 0.45)
        : const Color(0xFFF8FAFC);
    if (log != null) {
      cellBg = statusColor.withValues(alpha: isDark ? 0.22 : 0.12);
    } else if (isPayDay) {
      cellBg = const Color(0xFFF59E0B).withValues(alpha: isDark ? 0.22 : 0.12);
    } else if (isResetDay) {
      cellBg = const Color(0xFF10B981).withValues(alpha: isDark ? 0.22 : 0.12);
    }

    Color dayNumColor = isDark ? Colors.white : const Color(0xFF0F172A);
    if (date.weekday == DateTime.sunday) {
      dayNumColor = const Color(0xFFEF4444);
    } else if (date.weekday == DateTime.saturday) {
      dayNumColor = const Color(0xFF3B82F6);
    }

    return InkWell(
      onTap: compact ? null : () => _openWorkLogSheet(date),
      onLongPress:
          (compact || log == null) ? null : () => _confirmDeleteDay(date),
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(
            horizontal: compact ? 2 : 4, vertical: compact ? 3 : 4),
        decoration: BoxDecoration(
          color: cellBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected && !compact
                ? const Color(0xFF2563EB)
                : (isPayDay
                    ? const Color(0xFFF59E0B)
                    : (isResetDay
                        ? const Color(0xFF10B981)
                        : (isToday
                            ? const Color(0xFF2563EB)
                            : (log != null
                                ? statusColor.withValues(alpha: 0.45)
                                : (isDark
                                    ? Colors.white.withValues(alpha: 0.08)
                                    : const Color(0xFFE2E8F0)))))),
            width: (isSelected && !compact) || isPayDay
                ? 2.2
                : (isResetDay || isToday ? 2.0 : 1.0),
          ),
          boxShadow: isSelected && !compact
              ? [
                  BoxShadow(
                    color: const Color(0xFF2563EB).withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: _buildCellContent(
          isDark: isDark,
          date: date,
          log: log,
          dayNumColor: dayNumColor,
          isToday: isToday,
          isPayDay: isPayDay,
          isResetDay: isResetDay,
          compact: compact,
        ),
      ),
    );
  }

  Widget _buildCellContent({
    required bool isDark,
    required DateTime date,
    required WorkLog? log,
    required Color dayNumColor,
    required bool isToday,
    required bool isPayDay,
    required bool isResetDay,
    required bool compact,
  }) {
    final hasOt = log != null && log.otMinutesTotal > 0;

    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Top Row: Day number + Today/PayDay/Status indicator
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: isToday
                  ? BoxDecoration(
                      color: const Color(0xFFF59E0B),
                      borderRadius: BorderRadius.circular(6),
                    )
                  : (isPayDay
                      ? BoxDecoration(
                          color:
                              const Color(0xFFF59E0B).withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(6),
                        )
                      : (isResetDay
                          ? BoxDecoration(
                              color: const Color(0xFF10B981)
                                  .withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(6),
                            )
                          : null)),
              child: Text(
                '${date.day}',
                style: TextStyle(
                  fontSize: compact ? 10.5 : 11.5,
                  fontWeight: FontWeight.w800,
                  color: isToday
                      ? Colors.black
                      : (isPayDay
                          ? const Color(0xFFD97706)
                          : (isResetDay
                              ? const Color(0xFF059669)
                              : dayNumColor)),
                ),
              ),
            ),
            if (isPayDay)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
                  ),
                  borderRadius: BorderRadius.circular(5),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
                      blurRadius: 3,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: const Text('💰', style: TextStyle(fontSize: 8.5)),
              )
            else if (isResetDay)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF10B981), Color(0xFF059669)],
                  ),
                  borderRadius: BorderRadius.circular(5),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF10B981).withValues(alpha: 0.35),
                      blurRadius: 3,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: const Text('🔄', style: TextStyle(fontSize: 8.5)),
              )
            else if (log != null)
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: _statusColor(log.status, hasOt),
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),

        // Middle & Bottom Badges
        if (log != null) ...[
          if (log.status == WorkStatus.present ||
              log.status == WorkStatus.overtime) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 1.5),
              decoration: BoxDecoration(
                color: const Color(0xFF059669).withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(5),
              ),
              alignment: Alignment.center,
              child: Text(
                log.formattedRegularDuration,
                maxLines: 1,
                overflow: TextOverflow.clip,
                style: TextStyle(
                  fontSize: compact ? 8.5 : 9.5,
                  fontWeight: FontWeight.w800,
                  color: isDark
                      ? const Color(0xFF34D399)
                      : const Color(0xFF047857),
                ),
              ),
            ),
            if (hasOt)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 1.5),
                decoration: BoxDecoration(
                  color: const Color(0xFFD97706),
                  borderRadius: BorderRadius.circular(5),
                ),
                alignment: Alignment.center,
                child: Text(
                  log.formattedOtDuration,
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  style: TextStyle(
                    fontSize: compact ? 8.5 : 9.0,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              )
            else
              const SizedBox(height: 12),
          ] else if (log.status == WorkStatus.leavePaid) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFF7C3AED).withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(5),
              ),
              alignment: Alignment.center,
              child: Text(
                _tr('paid_leave'),
                style: TextStyle(
                  fontSize: compact ? 8.5 : 9.5,
                  fontWeight: FontWeight.w800,
                  color: isDark
                      ? const Color(0xFFC4B5FD)
                      : const Color(0xFF6D28D9),
                ),
              ),
            ),
            const SizedBox(height: 4),
          ] else if (log.status == WorkStatus.absentUnpaid) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFDC2626).withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(5),
              ),
              alignment: Alignment.center,
              child: Text(
                _tr('status_absent'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 8.0 : 8.5,
                  fontWeight: FontWeight.w800,
                  color: isDark
                      ? const Color(0xFFFCA5A5)
                      : const Color(0xFFB91C1C),
                ),
              ),
            ),
            const SizedBox(height: 4),
          ] else ...[
            Text(
              hasOt ? log.formattedOtDuration : _tr('badge_dayoff'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 8.5 : 9.0,
                fontWeight: FontWeight.w700,
                color: hasOt
                    ? const Color(0xFFD97706)
                    : (isDark ? Colors.white38 : const Color(0xFF94A3B8)),
              ),
            ),
            const SizedBox(height: 4),
          ],
        ] else if (isPayDay) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.45),
                width: 0.8,
              ),
            ),
            child: Text(
              _tr('badge_payday'),
              style: const TextStyle(
                fontSize: 8.5,
                fontWeight: FontWeight.w900,
                color: Color(0xFFD97706),
              ),
            ),
          ),
          const SizedBox(height: 4),
        ] else if (isResetDay) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: const Color(0xFF10B981).withValues(alpha: 0.45),
                width: 0.8,
              ),
            ),
            child: Text(
              _tr('badge_reset'),
              style: const TextStyle(
                fontSize: 8.5,
                fontWeight: FontWeight.w900,
                color: Color(0xFF059669),
              ),
            ),
          ),
          const SizedBox(height: 4),
        ] else
          const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildListView(bool isDark) {
    final logs = _monthLogs;
    if (logs.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(32),
        child: Center(
          child: Column(
            children: [
              Icon(Icons.event_busy_rounded,
                  size: 48,
                  color: isDark ? Colors.white24 : const Color(0xFFCBD5E1)),
              const SizedBox(height: 10),
              Text(
                _tr('no_records_this_month'),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white60 : const Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: logs.map((log) {
          final hasOt = log.otMinutesTotal > 0;
          final color = _statusColor(log.status, hasOt);
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Dismissible(
              key: ValueKey(_formatDateKey(log.date)),
              direction: DismissDirection.endToStart,
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 20),
                decoration: BoxDecoration(
                  color: const Color(0xFFDC2626),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(Icons.delete_outline_rounded,
                    color: Colors.white),
              ),
              onDismissed: (_) => _onDeleteWorkLog(log.date),
              child: InkWell(
                onTap: () => _openWorkLogSheet(log.date),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: color.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '${log.date.day}',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: color,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  _statusTitle(log.status),
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: isDark
                                        ? Colors.white
                                        : const Color(0xFF0F172A),
                                  ),
                                ),
                                if (log.checkIn != null &&
                                    log.checkOut != null) ...[
                                  const SizedBox(width: 8),
                                  Text(
                                    '${log.checkIn} - ${log.checkOut}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: isDark
                                          ? Colors.white60
                                          : const Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              log.note.isNotEmpty
                                  ? log.note
                                  : '${_tr('total_hours_label')}: ${log.formattedTotalDuration}',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: isDark
                                    ? Colors.white60
                                    : const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            log.formattedRegularDuration,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF059669),
                            ),
                          ),
                          if (hasOt)
                            Container(
                              margin: const EdgeInsets.only(top: 3),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFD97706),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '${log.formattedOtDuration} OT',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        onPressed: () => _confirmDeleteDay(log.date),
                        tooltip: _tr('btn_delete'),
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: Color(0xFFDC2626),
                          size: 20,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildMiniStatPill({
    required bool isDark,
    required IconData icon,
    required String label,
    required String value,
    required String subValue,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: color.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white60 : const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
                Text(
                  subValue,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color _statusColor(WorkStatus status, bool hasOt) {
    if (hasOt || status == WorkStatus.overtime) {
      return const Color(0xFFD97706);
    }
    switch (status) {
      case WorkStatus.present:
        return const Color(0xFF059669);
      case WorkStatus.leavePaid:
        return const Color(0xFF7C3AED);
      case WorkStatus.absentUnpaid:
        return const Color(0xFFDC2626);
      case WorkStatus.restDay:
        return const Color(0xFF64748B);
      case WorkStatus.overtime:
        return const Color(0xFFD97706);
    }
  }

  String _statusTitle(WorkStatus status) {
    switch (status) {
      case WorkStatus.present:
        return _tr('status_present');
      case WorkStatus.overtime:
        return _tr('status_ot');
      case WorkStatus.leavePaid:
        return _tr('status_leave');
      case WorkStatus.absentUnpaid:
        return _tr('status_absent');
      case WorkStatus.restDay:
        return _tr('status_dayoff');
    }
  }

  // Full-Screen Calendar Screenshot Modal
  void _showScreenshotModal(PayrollCalculation calc) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: isDark ? const Color(0xFF0B1120) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(9),
                      image: const DecorationImage(
                        image: AssetImage('assets/images/logo.jpg'),
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_tr('payslip_title')} • ${_monthTitle()}',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w900,
                            color:
                                isDark ? Colors.white : const Color(0xFF0F172A),
                          ),
                        ),
                        Text(
                          '${_tr('emp_name_label')}: ${_activeEmployee.name} • ${_tr('hourly_wage')}: ${calc.formattedHourly}/h',
                          style: TextStyle(
                            fontSize: 11,
                            color: isDark
                                ? Colors.white70
                                : const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Compact Full-Month Calendar
              _buildCalendarGrid(isDark, compact: true),
              const SizedBox(height: 10),
              // Net Salary Footer Box
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF1E3A8A), Color(0xFF1D4ED8)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${_tr('kpi_work_days')}: ${calc.workDays}d | ${_tr('kpi_regular_hours')}: ${calc.formattedRegularTime} | ${_tr('kpi_ot_hours')}: +${calc.formattedOtTime}',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_tr('hero_net_salary')}:',
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 10.5),
                            ),
                            Text(
                              calc.formattedNetWon,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '🇰🇭 ≈ ${calc.formattedNetKhr}',
                              style: const TextStyle(
                                color: Color(0xFFFDE68A),
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              '🇺🇸 ≈ ${calc.formattedNetUsd}',
                              style: const TextStyle(
                                color: Color(0xFF6EE7B7),
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _tr('screenshot_tip'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10.5,
                  color: isDark ? Colors.white54 : const Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openSalaryConfigDialog() {
    bool autoMoel = widget.salaryConfig.autoMinistryWage;
    int selectedYear = widget.salaryConfig.statutoryYear;
    SalaryType selectedType = widget.salaryConfig.type;
    String selectedCurrency = widget.salaryConfig.salaryCurrency;
    final baseCtrl = TextEditingController(
      text: widget.salaryConfig.salaryCurrency == 'USD'
          ? widget.salaryConfig.baseRate.toStringAsFixed(2)
          : widget.salaryConfig.baseRate.round().toString(),
    );
    final otCtrl = TextEditingController(
      text: widget.salaryConfig.salaryCurrency == 'USD'
          ? widget.salaryConfig.otHourlyRate.toStringAsFixed(2)
          : widget.salaryConfig.otHourlyRate.round().toString(),
    );
    final extraEntries =
        List<MoneyEntry>.from(widget.salaryConfig.extraSalaryEntries);
    String extraCurrency = selectedCurrency;
    final extraAmountCtrl = TextEditingController();
    final extraLabelCtrl = TextEditingController();

    String baseLabelForType(SalaryType t, String sym) {
      if (t == SalaryType.daily) return '${_tr('daily_rate_label')} ($sym/day)';
      if (t == SalaryType.monthly) {
        return '${_tr('monthly_salary_label')} ($sym/mo)';
      }
      return '${_tr('base_hourly_rate')} ($sym/hr)';
    }

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final info = KoreaMinimumWageService.getWageInfo(selectedYear);
          final sym = AppCurrency.symbol(selectedCurrency);

          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            title: Text(
              _tr('rate_setting_title'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Salary Type Selector (Hourly / Daily / Monthly)
                  Text(
                    _tr('salary_type_label'),
                    style: const TextStyle(
                        fontSize: 12.5, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      for (final entry in [
                        (SalaryType.hourly, _tr('salary_type_hourly')),
                        (SalaryType.daily, _tr('salary_type_daily')),
                        (SalaryType.monthly, _tr('salary_type_monthly')),
                      ])
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: ChoiceChip(
                              selected: selectedType == entry.$1,
                              label: SizedBox(
                                width: double.infinity,
                                child: Text(
                                  entry.$2,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800),
                                ),
                              ),
                              onSelected: (_) {
                                setDialogState(() {
                                  selectedType = entry.$1;
                                  if (selectedType != SalaryType.hourly) {
                                    autoMoel = false;
                                  }
                                });
                              },
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // 2. Auto Korea Ministry Wage Toggle (only for Hourly)
                  if (selectedType == SalaryType.hourly)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        _tr('auto_ministry_rate_title'),
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        _tr('auto_ministry_rate_desc'),
                        style: const TextStyle(fontSize: 11),
                      ),
                      value: autoMoel,
                      onChanged: (val) {
                        setDialogState(() {
                          autoMoel = val;
                          if (val) {
                            selectedCurrency = 'KRW';
                            baseCtrl.text = info.hourlyWon.round().toString();
                            otCtrl.text = info.otHourlyWon.round().toString();
                          }
                        });
                      },
                    ),

                  if (autoMoel && selectedType == SalaryType.hourly) ...[
                    const SizedBox(height: 6),
                    DropdownButtonFormField<int>(
                      initialValue: selectedYear,
                      decoration: InputDecoration(
                        labelText: _tr('statutory_year_selector'),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      items: KoreaMinimumWageService.supportedYears
                          .map((y) => DropdownMenuItem(
                                value: y,
                                child: Text(
                                  '$y (${KoreaMinimumWageService.getHourlyRate(y).round()} ₩/h)',
                                ),
                              ))
                          .toList(),
                      onChanged: (y) {
                        if (y != null) {
                          setDialogState(() {
                            selectedYear = y;
                            final w = KoreaMinimumWageService.getWageInfo(y);
                            baseCtrl.text = w.hourlyWon.round().toString();
                            otCtrl.text = w.otHourlyWon.round().toString();
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2563EB).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            info.summaryKm,
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                          Text(
                            '${info.noticeKo} • 209h: ${info.monthlyStandard209Won.round()} ₩',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    // 3. Currency Picker for Salary / Daily / Hourly Rate
                    const SizedBox(height: 6),
                    Text(
                      _tr('salary_currency_label'),
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: AppCurrency.supported.map((code) {
                        final active = selectedCurrency == code;
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: InkWell(
                              onTap: () {
                                setDialogState(() => selectedCurrency = code);
                              },
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 7),
                                decoration: BoxDecoration(
                                  color: active
                                      ? const Color(0xFF2563EB)
                                      : const Color(0xFF2563EB)
                                          .withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  '${AppCurrency.flag(code)} ${AppCurrency.symbol(code)}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: active
                                        ? Colors.white
                                        : const Color(0xFF2563EB),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: baseCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: baseLabelForType(selectedType, sym),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: otCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: '${_tr('ot_hourly_rate')} ($sym/hr)',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],

                  // 4. Multi-Currency Extra Monthly Allowances / Bonuses
                  const Divider(height: 22),
                  Text(
                    _tr('extra_salary_multi_currency_title'),
                    style: const TextStyle(
                        fontSize: 12.5, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: AppCurrency.supported.map((code) {
                      final active = extraCurrency == code;
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: InkWell(
                            onTap: () =>
                                setDialogState(() => extraCurrency = code),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 5),
                              decoration: BoxDecoration(
                                color: active
                                    ? const Color(0xFF059669)
                                    : const Color(0xFF059669)
                                        .withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '${AppCurrency.flag(code)} ${AppCurrency.symbol(code)}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: active
                                      ? Colors.white
                                      : const Color(0xFF059669),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: extraAmountCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: InputDecoration(
                            isDense: true,
                            hintText:
                                '${_tr('amount_hint')} (${AppCurrency.symbol(extraCurrency)})',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 9),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: extraLabelCtrl,
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: _tr('pay_label_hint'),
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 9),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton.filled(
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                        ),
                        onPressed: () {
                          final amt = double.tryParse(
                              extraAmountCtrl.text.trim().replaceAll(',', ''));
                          if (amt != null && amt > 0) {
                            setDialogState(() {
                              extraEntries.add(MoneyEntry(
                                amount: amt,
                                currency: extraCurrency,
                                label: extraLabelCtrl.text.trim(),
                              ));
                              extraAmountCtrl.clear();
                              extraLabelCtrl.clear();
                            });
                          }
                        },
                        icon: const Icon(Icons.add_rounded, size: 18),
                      ),
                    ],
                  ),
                  if (extraEntries.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: extraEntries.asMap().entries.map((e) {
                        return Chip(
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          label: Text(
                            '${AppCurrency.flag(e.value.currency)} ${e.value.formatted}${e.value.label.isNotEmpty ? ' • ${e.value.label}' : ''}',
                            style: const TextStyle(
                                fontSize: 11, fontWeight: FontWeight.w700),
                          ),
                          onDeleted: () => setDialogState(
                              () => extraEntries.removeAt(e.key)),
                        );
                      }).toList(),
                    ),
                  ],

                  const Divider(height: 22),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _openPayCycleDialog();
                      },
                      icon: const Icon(Icons.calendar_month_rounded, size: 18),
                      label: Text(_tr('dialog_pay_cycle_title')),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(_tr('btn_cancel')),
              ),
              FilledButton(
                onPressed: () {
                  final base = double.tryParse(
                          baseCtrl.text.trim().replaceAll(',', '')) ??
                      10320;
                  final ot = double.tryParse(
                          otCtrl.text.trim().replaceAll(',', '')) ??
                      (selectedType == SalaryType.hourly ? base * 1.5 : 0);
                  final pendingExtra = double.tryParse(
                      extraAmountCtrl.text.trim().replaceAll(',', ''));
                  if (pendingExtra != null && pendingExtra > 0) {
                    extraEntries.add(MoneyEntry(
                      amount: pendingExtra,
                      currency: extraCurrency,
                      label: extraLabelCtrl.text.trim(),
                    ));
                  }
                  widget.onUpdateConfig(
                    widget.salaryConfig.copyWith(
                      type: selectedType,
                      salaryCurrency:
                          (autoMoel && selectedType == SalaryType.hourly)
                              ? 'KRW'
                              : selectedCurrency,
                      autoMinistryWage:
                          autoMoel && selectedType == SalaryType.hourly,
                      statutoryYear: selectedYear,
                      baseRate: base,
                      otHourlyRate: ot,
                      extraSalaryEntries: extraEntries,
                    ),
                  );
                  Navigator.pop(ctx);
                },
                child: Text(_tr('btn_save')),
              ),
            ],
          );
        },
      ),
    );
  }

  void _openExchangeRateDialog() {
    final curKhr10k = ExchangeRateService.tenThousandWonToKhr(
        widget.salaryConfig.krwToKhrRate);
    final curUsdWon = ExchangeRateService.oneUsdToWon(
        widget.salaryConfig.krwToUsdRate);
    final curThb10k = ExchangeRateService.tenThousandWonToThb(
        widget.salaryConfig.krwToThbRate);

    final khrCtrl = TextEditingController(
      text: curKhr10k.round().toString(),
    );
    final usdCtrl = TextEditingController(
      text: curUsdWon.round().toString(),
    );
    final thbCtrl = TextEditingController(
      text: curThb10k.round().toString(),
    );
    bool isFetchingInDialog = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            title: Row(
              children: [
                const Icon(Icons.currency_exchange_rounded,
                    color: Color(0xFF059669)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _tr('exchange_rate_setting'),
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF059669).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFF059669).withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline_rounded,
                            size: 18, color: Color(0xFF059669)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            widget.language == AppLanguage.korean
                                ? '실시간 시장 공식 환율을 불러오거나 직접 입력할 수 있습니다.'
                                : (widget.language == AppLanguage.english
                                    ? 'Fetch live official bank rates or enter your remittance rates manually.'
                                    : 'ទាញយកហាងឆេងទីផ្សារផ្លូវការ ឬបញ្ចូលតម្លៃផ្ញើប្រាក់ជាក់ស្តែងរបស់អ្នក។'),
                            style: const TextStyle(fontSize: 11.5, height: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: khrCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: _tr('exchange_khr_input_label'),
                      prefixIcon: const Icon(Icons.monetization_on_outlined,
                          color: Color(0xFF059669)),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: usdCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: _tr('exchange_usd_input_label'),
                      prefixIcon: const Icon(Icons.attach_money_rounded,
                          color: Color(0xFF2563EB)),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: thbCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: _tr('exchange_thb_input_label'),
                      prefixIcon: const Icon(Icons.currency_exchange_rounded,
                          color: Color(0xFF7C3AED)),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF059669),
                        side: const BorderSide(color: Color(0xFF059669)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: isFetchingInDialog
                          ? null
                          : () async {
                              setDialogState(() => isFetchingInDialog = true);
                              final res =
                                  await ExchangeRateService.fetchLiveRates();
                              setDialogState(() {
                                isFetchingInDialog = false;
                                final tenK = (res.krwToKhr * 10000).round();
                                final oneUsd = res.krwToUsd > 0
                                    ? (1.0 / res.krwToUsd).round()
                                    : 1350;
                                final tenKThb = (res.krwToThb * 10000).round();
                                khrCtrl.text = tenK.toString();
                                usdCtrl.text = oneUsd.toString();
                                thbCtrl.text = tenKThb.toString();
                              });
                              setState(() {
                                _lastRateUpdated = res.lastUpdated;
                              });
                            },
                      icon: isFetchingInDialog
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Color(0xFF059669)),
                            )
                          : const Icon(Icons.sync_rounded, size: 18),
                      label: Text(
                        _tr('exchange_live_fetch_btn'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  if (_lastRateUpdated.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Center(
                      child: Text(
                        '${_tr('live_rate_badge')}: $_lastRateUpdated',
                        style: const TextStyle(
                            fontSize: 11, color: Color(0xFF64748B)),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(_tr('btn_cancel')),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF059669),
                ),
                onPressed: () async {
                  final khrVal =
                      double.tryParse(khrCtrl.text.trim()) ?? curKhr10k;
                  final usdVal =
                      double.tryParse(usdCtrl.text.trim()) ?? curUsdWon;
                  final thbVal =
                      double.tryParse(thbCtrl.text.trim()) ?? curThb10k;
                  final rates = await ExchangeRateService.saveManualRates(
                      khrVal, usdVal, thbVal);
                  widget.onUpdateConfig(
                    widget.salaryConfig.copyWith(
                      krwToKhrRate: rates.krwToKhr,
                      krwToUsdRate: rates.krwToUsd,
                      krwToThbRate: rates.krwToThb,
                    ),
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        behavior: SnackBarBehavior.floating,
                        backgroundColor: const Color(0xFF059669),
                        content: Text(
                          _tr('exchange_rate_updated'),
                          style: const TextStyle(
                              color: Colors.white, fontWeight: FontWeight.w700),
                        ),
                      ),
                    );
                  }
                },
                child: Text(_tr('btn_save')),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showAddEmployeeDialog() {
    final nameCtrl = TextEditingController();
    final roleCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(_tr('add_employee')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(
                labelText: _tr('emp_name_label'),
                hintText: widget.language == AppLanguage.korean
                    ? '예: 김민수, 이영희...'
                    : (widget.language == AppLanguage.english
                        ? 'e.g. John, Alex...'
                        : 'ឧ. សុខា, បូណា, ធីតា...'),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: roleCtrl,
              decoration: InputDecoration(
                labelText: _tr('emp_role_label'),
                hintText: widget.language == AppLanguage.korean
                    ? '예: 제조/공장, 농업, 건설...'
                    : (widget.language == AppLanguage.english
                        ? 'e.g. Factory, Farm, Construction...'
                        : 'ឧ. រោងចក្រ, កសិកម្ម, សំណង់...'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_tr('btn_cancel')),
          ),
          FilledButton(
            onPressed: () async {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;
              final newEmp = Employee(
                id: 'emp_${DateTime.now().millisecondsSinceEpoch}',
                name: name,
                role: roleCtrl.text.trim(),
              );
              final updated = [..._employees, newEmp];
              await StorageService.saveEmployees(updated);
              if (ctx.mounted) Navigator.pop(ctx);
              await _switchEmployee(newEmp.id);
              setState(() => _employees = updated);
            },
            child: Text(_tr('btn_save')),
          ),
        ],
      ),
    );
  }

  void _showEditEmployeeDialog(Employee emp) {
    final nameCtrl = TextEditingController(text: emp.name);
    final roleCtrl = TextEditingController(text: emp.role);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(_tr('edit_employee')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(labelText: _tr('emp_name_label')),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: roleCtrl,
              decoration: InputDecoration(labelText: _tr('emp_role_label')),
            ),
          ],
        ),
        actions: [
          if (_employees.length > 1)
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _confirmDeleteEmployee(emp);
              },
              style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFDC2626)),
              child: Text(_tr('delete_employee')),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_tr('btn_cancel')),
          ),
          FilledButton(
            onPressed: () async {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;
              final updated = _employees
                  .map((e) => e.id == emp.id
                      ? e.copyWith(name: name, role: roleCtrl.text.trim())
                      : e)
                  .toList();
              await StorageService.saveEmployees(updated);
              setState(() => _employees = updated);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(_tr('btn_save')),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteEmployee(Employee emp) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_tr('delete_employee')),
        content: Text(_tr('confirm_delete_emp')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_tr('btn_cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626)),
            onPressed: () async {
              final updated =
                  _employees.where((e) => e.id != emp.id).toList();
              await StorageService.saveEmployees(updated);
              if (ctx.mounted) Navigator.pop(ctx);
              setState(() => _employees = updated);
              await _switchEmployee(updated.first.id);
            },
            child: Text(_tr('btn_delete')),
          ),
        ],
      ),
    );
  }

  void _showWeekStartDialog() {
    showDialog(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(_tr('week_start_title')),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        children: [
          for (final entry in [
            (1, _tr('week_start_mon')),
            (7, _tr('week_start_sun')),
            (6, _tr('week_start_sat')),
          ])
            ListTile(
              leading: Icon(
                _weekStartDay == entry.$1
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: _weekStartDay == entry.$1
                    ? const Color(0xFF2563EB)
                    : null,
              ),
              title: Text(entry.$2),
              onTap: () async {
                await StorageService.saveWeekStartDay(entry.$1);
                setState(() => _weekStartDay = entry.$1);
                if (ctx.mounted) Navigator.pop(ctx);
              },
            ),
        ],
      ),
    );
  }

  void _openPayCycleDialog() {
    int currentPayDay = widget.salaryConfig.payDay;
    bool isAutoStart = widget.salaryConfig.cycleStartDay == null;
    int currentStartDay = widget.salaryConfig.effectiveCycleStartDay;
    bool useCycle = widget.salaryConfig.usePayCycle;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final autoResetDay = currentPayDay >= 31 ? 1 : currentPayDay + 1;
          final effectiveStart = isAutoStart ? autoResetDay : currentStartDay;

          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            title: Row(
              children: [
                const Icon(Icons.calendar_month_rounded, color: Color(0xFF2563EB)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _tr('dialog_pay_cycle_title'),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      _tr('enable_pay_cycle'),
                      style:
                          const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      _tr('enable_pay_cycle_desc'),
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    value: useCycle,
                    onChanged: (val) {
                      setDialogState(() => useCycle = val);
                    },
                  ),
                  const Divider(height: 18),
                  Text(
                    _tr('payday_select_label'),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<int>(
                    initialValue: currentPayDay,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.monetization_on_rounded,
                          color: Color(0xFFF59E0B)),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    items: List.generate(31, (i) => i + 1)
                        .map((d) => DropdownMenuItem(
                              value: d,
                              child: Text(
                                '${_tr('day_prefix')} $d${_tr('day_suffix')}${d == 10 ? ' (EPS Korea 🇰🇷)' : (d == 1 ? ' (1st)' : (d == 25 ? ' (25th)' : ''))}',
                                style: const TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                            ))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() {
                          currentPayDay = val;
                          if (isAutoStart) {
                            currentStartDay = val >= 31 ? 1 : val + 1;
                          }
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _tr('cycle_start_select_label'),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  RadioListTile<bool>(
                    contentPadding: EdgeInsets.zero,
                    value: true,
                    groupValue: isAutoStart,
                    title: Text(
                      _tr('auto_day_after_payday', {'day': autoResetDay.toString()}),
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      _tr('auto_day_after_desc'),
                      style: const TextStyle(fontSize: 11),
                    ),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() {
                          isAutoStart = true;
                          currentStartDay = autoResetDay;
                        });
                      }
                    },
                  ),
                  RadioListTile<bool>(
                    contentPadding: EdgeInsets.zero,
                    value: false,
                    groupValue: isAutoStart,
                    title: Text(
                      _tr('custom_start_day'),
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() => isAutoStart = false);
                      }
                    },
                  ),
                  if (!isAutoStart) ...[
                    const SizedBox(height: 4),
                    DropdownButtonFormField<int>(
                      initialValue: currentStartDay,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.play_circle_fill_rounded,
                            color: Color(0xFF10B981)),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      items: List.generate(31, (i) => i + 1)
                          .map((d) => DropdownMenuItem(
                                value: d,
                                child: Text('${_tr('day_prefix')} $d${_tr('day_suffix')}'),
                              ))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => currentStartDay = val);
                        }
                      },
                    ),
                  ],
                  const SizedBox(height: 14),
                  // Visual Preview Box
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2563EB).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFF2563EB).withValues(alpha: 0.25),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.info_outline_rounded,
                                size: 16, color: Color(0xFF2563EB)),
                            const SizedBox(width: 6),
                            Text(
                              _tr('cycle_preview_title'),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF1D4ED8),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${_tr('cycle_preview_start')} $effectiveStart\n'
                          '${_tr('cycle_preview_pay')} $currentPayDay\n'
                          '${_tr('cycle_preview_next')}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            height: 1.45,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(_tr('btn_cancel')),
              ),
              FilledButton(
                onPressed: () {
                  final newCfg = widget.salaryConfig.copyWith(
                    payDay: currentPayDay,
                    cycleStartDay: isAutoStart ? null : currentStartDay,
                    clearCycleStartDay: isAutoStart,
                    usePayCycle: useCycle,
                  );
                  widget.onUpdateConfig(newCfg);
                  Navigator.pop(ctx);
                },
                child: Text(_tr('btn_save')),
              ),
            ],
          );
        },
      ),
    );
  }

  void _confirmClearMonth() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(_tr('btn_clear_month')),
        content: Text(_tr('confirm_clear_month')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_tr('btn_cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626)),
            onPressed: () {
              Navigator.pop(ctx);
              _clearMonthRecords();
            },
            child: Text(_tr('btn_delete')),
          ),
        ],
      ),
    );
  }

  Future<void> _clearMonthRecords() async {
    final keysToRemove = _monthLogs.map((l) => _formatDateKey(l.date)).toSet();
    final updated = Map<String, WorkLog>.from(_workLogs)
      ..removeWhere((k, _) => keysToRemove.contains(k));
    setState(() => _workLogs = updated);
    await StorageService.saveEmployeeWorkLogs(_activeEmpId, updated);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_tr('month_cleared_success')),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}
