import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/payroll_model.dart';
import '../services/localization_service.dart';

class WorkLogSheet extends StatefulWidget {
  final DateTime date;
  final WorkLog? existingLog;
  final SalaryConfig config;
  final AppLanguage language;
  final ValueChanged<WorkLog> onSave;
  final VoidCallback? onDelete;

  const WorkLogSheet({
    super.key,
    required this.date,
    this.existingLog,
    required this.config,
    required this.language,
    required this.onSave,
    this.onDelete,
  });

  @override
  State<WorkLogSheet> createState() => _WorkLogSheetState();
}

class _WorkLogSheetState extends State<WorkLogSheet> {
  late WorkStatus _status;
  late int _regHours;
  late int _regMinutes;
  late int _otHours;
  late int _otMinutes;
  late int _lateMinutes;
  TimeOfDay _checkIn = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _checkOut = const TimeOfDay(hour: 17, minute: 0);
  late TextEditingController _noteController;
  late List<MoneyEntry> _customPayEntries;
  late bool _overrideCalculatedPay;
  String _selectedPayCurrency = 'KRW';
  final TextEditingController _payAmountCtrl = TextEditingController();
  final TextEditingController _payLabelCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final log = widget.existingLog;
    _selectedPayCurrency = widget.config.salaryCurrency;
    if (log != null) {
      _status = log.status;
      _regHours = log.regularHoursPart;
      _regMinutes = log.regularMinutesPart;
      _otHours = log.otHoursPart;
      _otMinutes = log.otMinutesPart;
      _lateMinutes = log.lateMinutes;
      _checkIn = _parseTime(log.checkIn) ?? const TimeOfDay(hour: 8, minute: 0);
      _checkOut =
          _parseTime(log.checkOut) ?? const TimeOfDay(hour: 17, minute: 0);
      _noteController = TextEditingController(text: log.note);
      _customPayEntries = List<MoneyEntry>.from(log.customPayEntries);
      _overrideCalculatedPay = log.overrideCalculatedPay;
    } else {
      final isSun = widget.date.weekday == DateTime.sunday;
      _status = isSun ? WorkStatus.restDay : WorkStatus.present;
      _regHours = isSun ? 0 : 8;
      _regMinutes = 0;
      _otHours = 0;
      _otMinutes = 0;
      _lateMinutes = 0;
      _noteController = TextEditingController();
      _customPayEntries = [];
      _overrideCalculatedPay = false;
    }
  }

  @override
  void dispose() {
    _noteController.dispose();
    _payAmountCtrl.dispose();
    _payLabelCtrl.dispose();
    super.dispose();
  }

  TimeOfDay? _parseTime(String? s) {
    if (s == null || !s.contains(':')) return null;
    final parts = s.split(':');
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h != null && m != null) {
      return TimeOfDay(hour: h, minute: m);
    }
    return null;
  }

  String _formatTime(TimeOfDay t) {
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  String _tr(String key) => LocalizationService.tr(widget.language, key);

  String _formatNumber(num val) {
    return val.round().toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (m) => '${m[1]},',
        );
  }

  double _totalCustomEntriesWon() {
    double sum = 0;
    for (final e in _customPayEntries) {
      sum += widget.config.toKrw(e.amount, e.currency);
    }
    final pendingAmt =
        double.tryParse(_payAmountCtrl.text.trim().replaceAll(',', ''));
    if (pendingAmt != null && pendingAmt > 0) {
      sum += widget.config.toKrw(pendingAmt, _selectedPayCurrency);
    }
    return sum;
  }

  void _addCustomPayEntry() {
    final raw = _payAmountCtrl.text.trim().replaceAll(',', '');
    final amount = double.tryParse(raw);
    if (amount == null || amount <= 0) return;
    HapticFeedback.lightImpact();
    setState(() {
      _customPayEntries.add(MoneyEntry(
        amount: amount,
        currency: _selectedPayCurrency,
        label: _payLabelCtrl.text.trim(),
      ));
      _payAmountCtrl.clear();
      _payLabelCtrl.clear();
    });
  }

  double _calculateDailyEarned() {
    final customWon = _totalCustomEntriesWon();
    if (_overrideCalculatedPay && customWon > 0) {
      return customWon;
    }
    if (_status == WorkStatus.absentUnpaid) return customWon;
    if (_status == WorkStatus.restDay && _otHours == 0 && _otMinutes == 0) {
      return customWon;
    }
    final baseRate = widget.config.getEffectiveBaseRate(widget.date.year);
    final otRate = widget.config.getEffectiveOtRate(widget.date.year);
    final regTotalHours = _regHours + (_regMinutes / 60.0);
    final otTotalHours = _otHours + (_otMinutes / 60.0);
    final lateDeduct = (_lateMinutes / 60.0) *
        widget.config.getEffectiveLateDeductionPerHour(widget.date.year);

    double baseEarned = 0;
    if (widget.config.type == SalaryType.hourly) {
      baseEarned = regTotalHours * baseRate;
    } else if (widget.config.type == SalaryType.daily) {
      baseEarned = baseRate;
    } else {
      baseEarned = (regTotalHours / 209.0) * baseRate;
    }
    final otEarned = otTotalHours * otRate;
    return (baseEarned + otEarned + customWon - lateDeduct)
        .clamp(0.0, double.infinity);
  }

  void _applyQuickPreset({
    required WorkStatus status,
    required int regH,
    required int regM,
    required int otH,
    required int otM,
    required TimeOfDay outTime,
  }) {
    HapticFeedback.selectionClick();
    setState(() {
      _status = status;
      _regHours = regH;
      _regMinutes = regM;
      _otHours = otH;
      _otMinutes = otM;
      _checkIn = const TimeOfDay(hour: 8, minute: 0);
      _checkOut = outTime;
    });
  }

  void _autoCalculateFromTimes() {
    HapticFeedback.lightImpact();
    int inMins = _checkIn.hour * 60 + _checkIn.minute;
    int outMins = _checkOut.hour * 60 + _checkOut.minute;
    if (outMins <= inMins) {
      outMins += 24 * 60;
    }
    int diff = outMins - inMins;
    // Subtract 60m lunch break if shift >= 6 hours
    if (diff >= 360) {
      diff -= 60;
    }
    // If working past 18:00, also subtract 30m dinner break if total raw span >= 10.5h (optional standard)
    final regMins = diff.clamp(0, 480);
    final extraMins = (diff - 480).clamp(0, 960);

    setState(() {
      _regHours = regMins ~/ 60;
      _regMinutes = regMins % 60;
      _otHours = extraMins ~/ 60;
      _otMinutes = extraMins % 60;
      _status = extraMins > 0 ? WorkStatus.overtime : WorkStatus.present;
    });
  }

  Future<void> _pickTime(bool isCheckIn) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isCheckIn ? _checkIn : _checkOut,
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        if (isCheckIn) {
          _checkIn = picked;
        } else {
          _checkOut = picked;
        }
      });
      _autoCalculateFromTimes();
    }
  }

  void _confirmDelete() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.delete_outline_rounded, color: Color(0xFFDC2626)),
            const SizedBox(width: 8),
            Expanded(child: Text(_tr('btn_delete'))),
          ],
        ),
        content: Text(_tr('confirm_delete_day')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_tr('btn_cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
              widget.onDelete?.call();
            },
            child: Text(_tr('btn_delete')),
          ),
        ],
      ),
    );
  }

  void _save() {
    HapticFeedback.mediumImpact();
    // Auto-capture any typed amount in the multi-currency daily pay input
    final finalEntries = List<MoneyEntry>.from(_customPayEntries);
    final pendingAmt =
        double.tryParse(_payAmountCtrl.text.trim().replaceAll(',', ''));
    if (pendingAmt != null && pendingAmt > 0) {
      finalEntries.add(MoneyEntry(
        amount: pendingAmt,
        currency: _selectedPayCurrency,
        label: _payLabelCtrl.text.trim(),
      ));
    }

    final regTotal = _regHours + (_regMinutes / 60.0);
    final otTotal = _otHours + (_otMinutes / 60.0);
    WorkStatus finalStatus = _status;
    if (_status == WorkStatus.present && otTotal > 0) {
      finalStatus = WorkStatus.overtime;
    }
    final log = WorkLog(
      date: widget.date,
      status: finalStatus,
      regularHours:
          (_status == WorkStatus.absentUnpaid || _status == WorkStatus.restDay)
              ? 0.0
              : regTotal,
      otHours: _status == WorkStatus.absentUnpaid ? 0.0 : otTotal,
      lateMinutes: _lateMinutes,
      checkIn: _formatTime(_checkIn),
      checkOut: _formatTime(_checkOut),
      note: _noteController.text.trim(),
      customPayEntries: finalEntries,
      overrideCalculatedPay: _overrideCalculatedPay,
    );
    Navigator.pop(context);
    widget.onSave(log);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final earnedWon = _calculateDailyEarned();
    final earnedKhr = earnedWon * widget.config.krwToKhrRate;
    final earnedUsd = earnedWon * widget.config.krwToUsdRate;
    final earnedThb = earnedWon * widget.config.krwToThbRate;
    final mq = MediaQuery.of(context);
    final bottomSystemInset = math.max(mq.padding.bottom, mq.viewPadding.bottom);
    final bottomKeyboard = mq.viewInsets.bottom;
    final bottomBarPadding = math.max(bottomSystemInset, bottomKeyboard) + 14.0;
    final dateStr =
        '${widget.date.year}-${widget.date.month.toString().padLeft(2, '0')}-${widget.date.day.toString().padLeft(2, '0')}';

    return Container(
      constraints: BoxConstraints(
        maxHeight: mq.size.height * 0.90,
      ),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle & Date Title
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 16, 4),
            child: Column(
              children: [
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.black26,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2563EB).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.edit_calendar_rounded,
                        color: Color(0xFF2563EB),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _tr('work_log_sheet_title'),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            '${_tr('date_label')}: $dateStr',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: isDark
                                  ? Colors.white60
                                  : const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (widget.existingLog != null && widget.onDelete != null)
                      IconButton(
                        onPressed: _confirmDelete,
                        icon: const Icon(Icons.delete_outline_rounded,
                            color: Color(0xFFDC2626)),
                        tooltip: _tr('btn_delete'),
                      ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),

          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Live Daily Earning Preview Banner
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 13),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF1E3A8A), Color(0xFF2563EB)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF2563EB).withValues(alpha: 0.25),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.payments_rounded,
                              color: Color(0xFFFDE68A), size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _tr('today_earning_label'),
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    '${_formatNumber(earnedWon)} ₩',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 19,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.black26,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      '≈ ${_formatNumber(earnedKhr)} ៛',
                                      style: const TextStyle(
                                        color: Color(0xFFFDE68A),
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.black26,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      '≈ \$${earnedUsd.toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        color: Color(0xFF6EE7B7),
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  if (earnedThb > 0)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.black26,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '≈ ${_formatNumber(earnedThb)} ฿',
                                        style: const TextStyle(
                                          color: Color(0xFF93C5FD),
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // 2. Quick Presets
                  Text(
                    _tr('quick_presets'),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white70 : const Color(0xFF475569),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _buildPresetChip(
                        label: _tr('preset_8h'),
                        icon: Icons.check_circle_outline_rounded,
                        color: const Color(0xFF059669),
                        isSelected: _status == WorkStatus.present &&
                            _regHours == 8 &&
                            _regMinutes == 0 &&
                            _otHours == 0 &&
                            _otMinutes == 0,
                        onTap: () => _applyQuickPreset(
                          status: WorkStatus.present,
                          regH: 8,
                          regM: 0,
                          otH: 0,
                          otM: 0,
                          outTime: const TimeOfDay(hour: 17, minute: 0),
                        ),
                      ),
                      _buildPresetChip(
                        label: _tr('preset_8h30m'),
                        icon: Icons.bolt_rounded,
                        color: const Color(0xFF2563EB),
                        isSelected: _regHours == 8 &&
                            _otHours == 0 &&
                            _otMinutes == 30,
                        onTap: () => _applyQuickPreset(
                          status: WorkStatus.overtime,
                          regH: 8,
                          regM: 0,
                          otH: 0,
                          otM: 30,
                          outTime: const TimeOfDay(hour: 17, minute: 30),
                        ),
                      ),
                      _buildPresetChip(
                        label: _tr('preset_8h45m'),
                        icon: Icons.bolt_rounded,
                        color: const Color(0xFF2563EB),
                        isSelected: _regHours == 8 &&
                            _otHours == 0 &&
                            _otMinutes == 45,
                        onTap: () => _applyQuickPreset(
                          status: WorkStatus.overtime,
                          regH: 8,
                          regM: 0,
                          otH: 0,
                          otM: 45,
                          outTime: const TimeOfDay(hour: 17, minute: 45),
                        ),
                      ),
                      _buildPresetChip(
                        label: _tr('preset_10h15m'),
                        icon: Icons.local_fire_department_rounded,
                        color: const Color(0xFFD97706),
                        isSelected: _regHours == 8 &&
                            _otHours == 2 &&
                            _otMinutes == 15,
                        onTap: () => _applyQuickPreset(
                          status: WorkStatus.overtime,
                          regH: 8,
                          regM: 0,
                          otH: 2,
                          otM: 15,
                          outTime: const TimeOfDay(hour: 19, minute: 15),
                        ),
                      ),
                      _buildPresetChip(
                        label: _tr('preset_10h30m'),
                        icon: Icons.local_fire_department_rounded,
                        color: const Color(0xFFD97706),
                        isSelected: _regHours == 8 &&
                            _otHours == 2 &&
                            _otMinutes == 30,
                        onTap: () => _applyQuickPreset(
                          status: WorkStatus.overtime,
                          regH: 8,
                          regM: 0,
                          otH: 2,
                          otM: 30,
                          outTime: const TimeOfDay(hour: 19, minute: 30),
                        ),
                      ),
                      _buildPresetChip(
                        label: _tr('preset_12h'),
                        icon: Icons.stars_rounded,
                        color: const Color(0xFFEA580C),
                        isSelected: _regHours == 8 &&
                            _otHours == 4 &&
                            _otMinutes == 0,
                        onTap: () => _applyQuickPreset(
                          status: WorkStatus.overtime,
                          regH: 8,
                          regM: 0,
                          otH: 4,
                          otM: 0,
                          outTime: const TimeOfDay(hour: 21, minute: 0),
                        ),
                      ),
                      _buildPresetChip(
                        label: _tr('preset_dayoff'),
                        icon: Icons.weekend_rounded,
                        color: const Color(0xFF64748B),
                        isSelected: _status == WorkStatus.restDay &&
                            _otHours == 0 &&
                            _otMinutes == 0,
                        onTap: () => _applyQuickPreset(
                          status: WorkStatus.restDay,
                          regH: 0,
                          regM: 0,
                          otH: 0,
                          otM: 0,
                          outTime: const TimeOfDay(hour: 8, minute: 0),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // 3. Status Selector Pills
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildStatusOption(
                            WorkStatus.present,
                            _tr('status_present'),
                            Icons.work_rounded,
                            const Color(0xFF059669)),
                        const SizedBox(width: 8),
                        _buildStatusOption(
                            WorkStatus.overtime,
                            _tr('status_ot'),
                            Icons.bolt_rounded,
                            const Color(0xFFD97706)),
                        const SizedBox(width: 8),
                        _buildStatusOption(
                            WorkStatus.leavePaid,
                            _tr('status_leave'),
                            Icons.event_available_rounded,
                            const Color(0xFF7C3AED)),
                        const SizedBox(width: 8),
                        _buildStatusOption(
                            WorkStatus.absentUnpaid,
                            _tr('status_absent'),
                            Icons.cancel_outlined,
                            const Color(0xFFDC2626)),
                        const SizedBox(width: 8),
                        _buildStatusOption(
                            WorkStatus.restDay,
                            _tr('status_dayoff'),
                            Icons.weekend_rounded,
                            const Color(0xFF64748B)),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // 4. Check-In / Check-Out Pickers
                  if (_status != WorkStatus.absentUnpaid) ...[
                    Row(
                      children: [
                        Expanded(
                          child: _buildTimePickerTile(
                            isDark: isDark,
                            label: _tr('check_in'),
                            time: _formatTime(_checkIn),
                            icon: Icons.login_rounded,
                            accent: const Color(0xFF059669),
                            onTap: () => _pickTime(true),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildTimePickerTile(
                            isDark: isDark,
                            label: _tr('check_out'),
                            time: _formatTime(_checkOut),
                            icon: Icons.logout_rounded,
                            accent: const Color(0xFF2563EB),
                            onTap: () => _pickTime(false),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // 5. Regular & OT Duration Pickers
                    _buildDurationPicker(
                      isDark: isDark,
                      title: _tr('regular_work_time'),
                      hours: _regHours,
                      minutes: _regMinutes,
                      accent: const Color(0xFF059669),
                      onHoursChanged: (v) =>
                          setState(() => _regHours = v.clamp(0, 24)),
                      onMinutesChanged: (v) =>
                          setState(() => _regMinutes = v.clamp(0, 59)),
                    ),
                    const SizedBox(height: 10),
                    _buildDurationPicker(
                      isDark: isDark,
                      title: _tr('ot_work_time'),
                      hours: _otHours,
                      minutes: _otMinutes,
                      accent: const Color(0xFFD97706),
                      onHoursChanged: (v) => setState(() {
                        _otHours = v.clamp(0, 24);
                        if (_otHours > 0) _status = WorkStatus.overtime;
                      }),
                      onMinutesChanged: (v) => setState(() {
                        _otMinutes = v.clamp(0, 59);
                        if (_otMinutes > 0) _status = WorkStatus.overtime;
                      }),
                    ),
                    const SizedBox(height: 10),

                    // Late Minutes Row
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF1E293B)
                            : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isDark
                              ? Colors.white10
                              : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.timer_off_outlined,
                              size: 18, color: Color(0xFFDC2626)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _tr('late_mins'),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF1E293B),
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => setState(() =>
                                _lateMinutes = (_lateMinutes - 5).clamp(0, 480)),
                            icon: const Icon(Icons.remove_circle_outline,
                                size: 20),
                            visualDensity: VisualDensity.compact,
                          ),
                          Text(
                            '$_lateMinutes ${_tr('minutes_unit')}',
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFDC2626),
                            ),
                          ),
                          IconButton(
                            onPressed: () => setState(() =>
                                _lateMinutes = (_lateMinutes + 5).clamp(0, 480)),
                            icon:
                                const Icon(Icons.add_circle_outline, size: 20),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // 5.5 Multi-Currency Daily Pay / Bonus Card
                  _buildMultiCurrencyDailyPayCard(isDark),
                  const SizedBox(height: 12),

                  // 6. Note Input
                  TextField(
                    controller: _noteController,
                    decoration: InputDecoration(
                      labelText: _tr('note_label'),
                      hintText: _tr('note_hint'),
                      prefixIcon: const Icon(Icons.notes_rounded, size: 20),
                      filled: true,
                      fillColor: isDark
                          ? const Color(0xFF1E293B)
                          : const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),

          // 7. Pinned Bottom Save & Delete Bar (Safe above Android Nav Bar & iOS Home Indicator)
          Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0F172A) : Colors.white,
              border: Border(
                top: BorderSide(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : const Color(0xFFE2E8F0),
                ),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.06),
                  blurRadius: 12,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            padding: EdgeInsets.fromLTRB(18, 12, 18, bottomBarPadding),
            child: Row(
              children: [
                if (widget.existingLog != null && widget.onDelete != null) ...[
                  Expanded(
                    flex: 2,
                    child: OutlinedButton.icon(
                      onPressed: _confirmDelete,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFDC2626),
                        side: const BorderSide(
                            color: Color(0xFFDC2626), width: 1.4),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      icon: const Icon(Icons.delete_forever_rounded, size: 20),
                      label: Text(
                        _tr('btn_delete'),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  flex: 3,
                  child: FilledButton.icon(
                    onPressed: _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const Icon(Icons.check_circle_rounded),
                    label: Text(
                      _tr('btn_save'),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMultiCurrencyDailyPayCard(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF059669).withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.currency_exchange_rounded,
                  size: 18, color: Color(0xFF059669)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _tr('daily_multi_currency_pay_title'),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Currency selector pills
          Row(
            children: AppCurrency.supported.map((code) {
              final active = _selectedPayCurrency == code;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: InkWell(
                    onTap: () => setState(() => _selectedPayCurrency = code),
                    borderRadius: BorderRadius.circular(10),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: active
                            ? const Color(0xFF059669)
                            : (isDark
                                ? const Color(0xFF0F172A)
                                : Colors.white),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: active
                              ? const Color(0xFF059669)
                              : (isDark
                                  ? Colors.white12
                                  : const Color(0xFFCBD5E1)),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '${AppCurrency.flag(code)} ${AppCurrency.symbol(code)}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: active
                              ? Colors.white
                              : (isDark
                                  ? Colors.white70
                                  : const Color(0xFF334155)),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _payAmountCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText:
                        '${_tr('amount_hint')} (${AppCurrency.symbol(_selectedPayCurrency)})',
                    filled: true,
                    fillColor: isDark ? const Color(0xFF0F172A) : Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(11),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 10),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _payLabelCtrl,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: _tr('pay_label_hint'),
                    filled: true,
                    fillColor: isDark ? const Color(0xFF0F172A) : Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(11),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 10),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              FilledButton(
                onPressed: _addCustomPayEntry,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF059669),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(42, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
                child: const Icon(Icons.add_rounded, size: 20),
              ),
            ],
          ),
          if (_customPayEntries.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _customPayEntries.asMap().entries.map((entry) {
                final idx = entry.key;
                final item = entry.value;
                return Chip(
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  backgroundColor:
                      const Color(0xFF059669).withValues(alpha: 0.14),
                  side: BorderSide(
                    color: const Color(0xFF059669).withValues(alpha: 0.35),
                  ),
                  label: Text(
                    '${AppCurrency.flag(item.currency)} ${item.formatted}${item.label.isNotEmpty ? ' • ${item.label}' : ''}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: isDark
                          ? const Color(0xFF6EE7B7)
                          : const Color(0xFF047857),
                    ),
                  ),
                  deleteIcon: const Icon(Icons.close_rounded, size: 16),
                  onDeleted: () {
                    setState(() => _customPayEntries.removeAt(idx));
                  },
                );
              }).toList(),
            ),
          ],
          if (_customPayEntries.isNotEmpty ||
              _payAmountCtrl.text.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(
                _tr('override_daily_pay_label'),
                style:
                    const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
              ),
              value: _overrideCalculatedPay,
              activeThumbColor: const Color(0xFF059669),
              onChanged: (v) => setState(() => _overrideCalculatedPay = v),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPresetChip({
    required String label,
    required IconData icon,
    required Color color,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? color : color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? color : color.withValues(alpha: 0.3),
            width: 1.2,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: isSelected ? Colors.white : color),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isSelected ? Colors.white : color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusOption(
      WorkStatus s, String label, IconData icon, Color color) {
    final selected = _status == s;
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() {
          _status = s;
          if (s == WorkStatus.absentUnpaid || s == WorkStatus.restDay) {
            _regHours = 0;
            _regMinutes = 0;
            if (s == WorkStatus.absentUnpaid) {
              _otHours = 0;
              _otMinutes = 0;
            }
          } else if (_regHours == 0 && _regMinutes == 0) {
            _regHours = 8;
          }
        });
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? color : color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? color : color.withValues(alpha: 0.25),
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: selected ? Colors.white : color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimePickerTile({
    required bool isDark,
    required String label,
    required String time,
    required IconData icon,
    required Color accent,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: accent.withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: accent),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: isDark ? Colors.white60 : const Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    time,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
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

  Widget _buildDurationPicker({
    required bool isDark,
    required String title,
    required int hours,
    required int minutes,
    required Color accent,
    required ValueChanged<int> onHoursChanged,
    required ValueChanged<int> onMinutesChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: accent.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : const Color(0xFF1E293B),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              // Hours Stepper
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF0F172A) : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        onPressed: () => onHoursChanged(hours - 1),
                        icon: const Icon(Icons.remove_rounded, size: 18),
                        visualDensity: VisualDensity.compact,
                      ),
                      Text(
                        '$hours ${_tr('hours_unit')}',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
                      IconButton(
                        onPressed: () => onHoursChanged(hours + 1),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // Minutes Stepper (15m steps)
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF0F172A) : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        onPressed: () =>
                            onMinutesChanged((minutes - 15) < 0 ? 45 : minutes - 15),
                        icon: const Icon(Icons.remove_rounded, size: 18),
                        visualDensity: VisualDensity.compact,
                      ),
                      Text(
                        '$minutes ${_tr('minutes_unit')}',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
                      IconButton(
                        onPressed: () =>
                            onMinutesChanged((minutes + 15) % 60),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
