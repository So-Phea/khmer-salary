import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/payroll_model.dart';
import '../services/localization_service.dart';

class PayslipModal extends StatefulWidget {
  final PayrollCalculation calculation;
  final SalaryConfig config;
  final DateTime month;
  final String employeeName;
  final String employeeRole;
  final AppLanguage language;

  const PayslipModal({
    super.key,
    required this.calculation,
    required this.config,
    required this.month,
    required this.employeeName,
    this.employeeRole = '',
    required this.language,
  });

  @override
  State<PayslipModal> createState() => _PayslipModalState();
}

class _PayslipModalState extends State<PayslipModal> {
  bool _cleanScreenshotMode = false;

  String _tr(String key) => LocalizationService.tr(widget.language, key);

  String _monthLabel() {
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
    final m = widget.month.month;
    final y = widget.month.year;
    if (widget.language == AppLanguage.khmer) {
      return 'ខែ${khMonths[m - 1]} ឆ្នាំ $y ($y.${m.toString().padLeft(2, '0')})';
    } else if (widget.language == AppLanguage.korean) {
      return '$y년 ${m.toString().padLeft(2, '0')}월 귀속';
    }
    return '${m.toString().padLeft(2, '0')} / $y';
  }

  void _copyPayslipText(BuildContext context, {bool forMessenger = false}) {
    final c = widget.calculation;
    final mStr =
        '${widget.month.year}-${widget.month.month.toString().padLeft(2, '0')}';
    final tenKRate = (widget.config.krwToKhrRate * 10000).round();
    final start = widget.config
        .getCycleStartDate(widget.month.year, widget.month.month);
    final end =
        widget.config.getCycleEndDate(widget.month.year, widget.month.month);
    final cycleInfo = widget.config.usePayCycle
        ? '📅 វដ្តការងារ / 귀속기간: ${start.day}/${start.month}/${start.year} ~ ${end.day}/${end.month}/${end.year}\n💰 ថ្ងៃបើកប្រាក់ខែ / 지급일: ថ្ងៃទី ${widget.config.payDay} (រាប់ម៉ោងថ្មី: ថ្ងៃទី ${widget.config.effectiveCycleStartDay})\n'
        : '';

    final text = '''
━━━━━━━━━━━━━━━━━━━━━━
📋 វិក្កយបត្រប្រាក់ខែ / 급여명세서 (Khmer Salary)
📅 ខែ / 귀속월: $mStr
$cycleInfo👤 បុគ្គលិក / 성명: ${widget.employeeName}${widget.employeeRole.isNotEmpty ? ' (${widget.employeeRole})' : ''}
━━━━━━━━━━━━━━━━━━━━━━
⏱ សេចក្តីសង្ខេបម៉ោងការងារ / 근태내역:
• ថ្ងៃធ្វើការ / 총 근무일수: ${c.workDays} ថ្ងៃ (일)
• ម៉ោងធម្មតា / 기본근무시간: ${c.formattedRegularTime}
• ថែមម៉ោង OT / 연장근로(OT): ${c.formattedOtTime}
• សរុបម៉ោង / 총 근무시간: ${c.formattedTotalTime}
• ឈប់មានច្បាប់ / 유급휴가: ${c.paidLeaveDays} ថ្ងៃ
• អវត្តមានឥតច្បាប់ / 무단결근: ${c.absentDays} ថ្ងៃ
• មកយឺតសរុប / 지각시간: ${c.totalLateMinutes} នាទី (분)
━━━━━━━━━━━━━━━━━━━━━━
💰 គណនាប្រាក់ខែ / 급여내역 (KRW ₩):
• ប្រាក់ម៉ោងគោល / 시급: ${c.formattedHourly}/h (OT: ${c.formattedOt}/h)
+ ប្រាក់ខែគោល / 기본급: ${c.formattedBaseWon}
+ ប្រាក់ថែមម៉ោង / 연장근로수당(OT): ${c.formattedOtWon}
- ប្រាក់កាត់កង / 결근·지각 공제: -${c.formattedDeductionsWon}
━━━━━━━━━━━━━━━━━━━━━━
✅ ប្រាក់ខែជាក់ស្តែង (NET PAY / 실수령액):
👉 ${c.formattedNetWon}
🇰🇭 ប៉ាន់ស្មានផ្ញើទៅផ្ទះ (KHR): ≈ ${c.formattedNetKhr}
   (អត្រា 1 ម៉ឺនវ៉ុន = $tenKRate ៛)
🇺🇸 ប៉ាន់ស្មានជាដុល្លារ (USD): ≈ ${c.formattedNetUsd}
━━━━━━━━━━━━━━━━━━━━━━''';

    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF059669),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Colors.white),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                forMessenger
                    ? 'បានចម្លង និងត្រៀមរួចរាល់សម្រាប់ផ្ញើទៅ Telegram / KakaoTalk!'
                    : 'បានចម្លងវិក្កយបត្រប្រាក់ខែ (한국어/ខ្មែរ) ទៅ Clipboard រួចរាល់!',
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final c = widget.calculation;
    final tenKRate = (widget.config.krwToKhrRate * 10000).round();

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.93,
      ),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Top Handle & Quick Controls
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 16, 6),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.black26,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => setState(
                      () => _cleanScreenshotMode = !_cleanScreenshotMode),
                  style: TextButton.styleFrom(
                    foregroundColor: _cleanScreenshotMode
                        ? const Color(0xFFD97706)
                        : (isDark ? Colors.white70 : const Color(0xFF334155)),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  ),
                  icon: Icon(
                    _cleanScreenshotMode
                        ? Icons.visibility_rounded
                        : Icons.camera_alt_outlined,
                    size: 17,
                  ),
                  label: Text(
                    _cleanScreenshotMode
                        ? 'បង្ហាញប៊ូតុងវិញ'
                        : 'មុខងារថត Screenshot',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, size: 22),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),

          // Scrollable Receipt Card
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Container(
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : const Color(0xFFE2E8F0),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.07),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Official Payslip Gradient Banner
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Color(0xFF1E3A8A),
                            Color(0xFF1D4ED8),
                            Color(0xFF312E81),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius:
                            BorderRadius.vertical(top: Radius.circular(23)),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                      color: Colors.white38, width: 1.5),
                                  image: const DecorationImage(
                                    image: AssetImage('assets/images/logo.jpg'),
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _tr('payslip_header'),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      widget.config.usePayCycle
                                          ? 'វដ្ត: ${widget.config.getCycleStartDate(widget.month.year, widget.month.month).day}/${widget.config.getCycleStartDate(widget.month.year, widget.month.month).month} ➔ ${widget.config.getCycleEndDate(widget.month.year, widget.month.month).day}/${widget.config.getCycleEndDate(widget.month.year, widget.month.month).month} (បើកលុយថ្ងៃទី ${widget.config.payDay})'
                                          : '월간 급여명세서 • ${_monthLabel()}',
                                      style: TextStyle(
                                        color: Colors.white.withValues(alpha: 0.9),
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF59E0B)
                                      .withValues(alpha: 0.22),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: const Color(0xFFFBBF24)
                                        .withValues(alpha: 0.6),
                                  ),
                                ),
                                child: const Text(
                                  'MOEL 1.5x',
                                  style: TextStyle(
                                    color: Color(0xFFFDE68A),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          // Employee & Rate Info Strip
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.16),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.badge_rounded,
                                    color: Color(0xFFFDE68A), size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        widget.employeeName,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      if (widget.employeeRole.isNotEmpty)
                                        Text(
                                          widget.employeeRole,
                                          style: TextStyle(
                                            color: Colors.white
                                                .withValues(alpha: 0.75),
                                            fontSize: 11,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      'ម៉ោងគោល: ${c.formattedHourly}/h',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      'ថែមម៉ោង OT: ${c.formattedOt}/h',
                                      style: const TextStyle(
                                        color: Color(0xFFFDE68A),
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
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

                    // 2. Section: Attendance & Work Hours (2x3 Grid)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.access_time_filled_rounded,
                                  size: 17,
                                  color: isDark
                                      ? const Color(0xFF60A5FA)
                                      : const Color(0xFF1D4ED8)),
                              const SizedBox(width: 6),
                              Text(
                                'សេចក្តីសង្ខេបម៉ោងការងារ • 근태 및 근무내역',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: isDark
                                      ? Colors.white
                                      : const Color(0xFF0F172A),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _buildMetricChip(
                                  isDark: isDark,
                                  label: 'ថ្ងៃធ្វើការ / 근무일수',
                                  value: '${c.workDays} ថ្ងៃ',
                                  icon: Icons.calendar_today_rounded,
                                  accent: const Color(0xFF2563EB),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _buildMetricChip(
                                  isDark: isDark,
                                  label: 'ម៉ោងធម្មតា / 기본시간',
                                  value: c.formattedRegularTime,
                                  icon: Icons.schedule_rounded,
                                  accent: const Color(0xFF059669),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _buildMetricChip(
                                  isDark: isDark,
                                  label: 'ថែមម៉ោង / 연장(OT)',
                                  value: '+${c.formattedOtTime}',
                                  icon: Icons.bolt_rounded,
                                  accent: const Color(0xFFD97706),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: _buildMetricChip(
                                  isDark: isDark,
                                  label: 'សរុបម៉ោង / 총 시간',
                                  value: c.formattedTotalTime,
                                  icon: Icons.timer_rounded,
                                  accent: const Color(0xFF4F46E5),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _buildMetricChip(
                                  isDark: isDark,
                                  label: 'ឈប់ច្បាប់ / 유급휴가',
                                  value: '${c.paidLeaveDays} ថ្ងៃ',
                                  icon: Icons.event_available_rounded,
                                  accent: const Color(0xFF7C3AED),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _buildMetricChip(
                                  isDark: isDark,
                                  label: 'អវត្តមាន/យឺត / 결근·지각',
                                  value:
                                      '${c.absentDays}d / ${c.totalLateMinutes}m',
                                  icon: Icons.warning_amber_rounded,
                                  accent: const Color(0xFFDC2626),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // 3. Section: Itemized Salary Calculation
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF0F172A).withValues(alpha: 0.65)
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isDark
                                ? Colors.white10
                                : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.receipt_long_rounded,
                                    size: 16,
                                    color: isDark
                                        ? const Color(0xFF34D399)
                                        : const Color(0xFF059669)),
                                const SizedBox(width: 6),
                                Text(
                                  'គណនាប្រាក់ខែលម្អិត • 급여 계산 내역 (KRW ₩)',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: isDark
                                        ? Colors.white
                                        : const Color(0xFF0F172A),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            _buildRow(
                              isDark: isDark,
                              title: 'ប្រាក់ខែគោល (기본급)',
                              subtitle:
                                  '${c.formattedRegularTime} × ${c.formattedHourly}/h',
                              amount: '+ ${c.formattedBaseWon}',
                              amountColor: isDark
                                  ? Colors.white
                                  : const Color(0xFF0F172A),
                            ),
                            const Divider(height: 16),
                            _buildRow(
                              isDark: isDark,
                              title: 'ប្រាក់ថែមម៉ោង OT 1.5x (연장근로수당)',
                              subtitle:
                                  '${c.formattedOtTime} × ${c.formattedOt}/h',
                              amount: '+ ${c.formattedOtWon}',
                              amountColor: const Color(0xFFD97706),
                            ),
                            if ((c.dailyBonusWon + c.monthlyExtrasWon) > 0) ...[
                              const Divider(height: 16),
                              _buildRow(
                                isDark: isDark,
                                title: 'ប្រាក់បន្ថែម / រង្វាន់ (추가수당·보너스)',
                                subtitle: 'KRW / USD / KHR / THB',
                                amount: '+ ${c.formattedExtrasWon}',
                                amountColor: const Color(0xFF059669),
                              ),
                            ],
                            if (c.deductionsWon > 0 ||
                                c.absentDays > 0 ||
                                c.totalLateMinutes > 0) ...[
                              const Divider(height: 16),
                              _buildRow(
                                isDark: isDark,
                                title: 'ប្រាក់កាត់កង (결근/지각 공제)',
                                subtitle:
                                    'អវត្តមាន ${c.absentDays} ថ្ងៃ • យឺត ${c.totalLateMinutes} នាទី',
                                amount: '- ${c.formattedDeductionsWon}',
                                amountColor: const Color(0xFFDC2626),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),

                    // Perforated Receipt Divider
                    SizedBox(
                      height: 20,
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 20,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF0F172A)
                                  : const Color(0xFFF1F5F9),
                              borderRadius: const BorderRadius.horizontal(
                                  right: Radius.circular(10)),
                            ),
                          ),
                          Expanded(
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                final count =
                                    (constraints.maxWidth / 10).floor();
                                return Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: List.generate(
                                    count,
                                    (_) => Container(
                                      width: 5,
                                      height: 1.5,
                                      color: isDark
                                          ? Colors.white24
                                          : const Color(0xFFCBD5E1),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          Container(
                            width: 10,
                            height: 20,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF0F172A)
                                  : const Color(0xFFF1F5F9),
                              borderRadius: const BorderRadius.horizontal(
                                  left: Radius.circular(10)),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // 4. Triple-Currency Net Pay Highlight Card
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              Color(0xFF0F172A),
                              Color(0xFF1E3A8A),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF1E3A8A)
                                  .withValues(alpha: 0.35),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'ប្រាក់ខែសុទ្ធសរុប (NET SALARY / 실수령액)',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF10B981)
                                        .withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Text(
                                    'KRW ₩',
                                    style: TextStyle(
                                      color: Color(0xFF6EE7B7),
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              c.formattedNetWon,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 28,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.5,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: Colors.white
                                            .withValues(alpha: 0.14),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          '🇰🇭 ប៉ាន់ស្មានផ្ញើទៅផ្ទះ (KHR)',
                                          style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          c.formattedNetKhr,
                                          style: const TextStyle(
                                            color: Color(0xFFFDE68A),
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        Text(
                                          '1 ម៉ឺនវ៉ុន ≈ $tenKRate ៛',
                                          style: TextStyle(
                                            color: Colors.white
                                                .withValues(alpha: 0.65),
                                            fontSize: 10,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: Colors.white
                                            .withValues(alpha: 0.14),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          '🇺🇸 គិតជាដុល្លារ (USD \$)',
                                          style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          c.formattedNetUsd,
                                          style: const TextStyle(
                                            color: Color(0xFF6EE7B7),
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        Text(
                                          '1 ₩ ≈ ${widget.config.krwToKhrRate.toStringAsFixed(2)} ៛',
                                          style: TextStyle(
                                            color: Colors.white
                                                .withValues(alpha: 0.65),
                                            fontSize: 10,
                                          ),
                                        ),
                                      ],
                                    ),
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
            ),
          ),

          // Action Buttons (hidden when Clean Screenshot Mode is enabled)
          if (!_cleanScreenshotMode)
            Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                6,
                16,
                math.max(
                      MediaQuery.of(context).padding.bottom,
                      MediaQuery.of(context).viewPadding.bottom,
                    ) +
                    14,
              ),
              child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _copyPayslipText(context),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          side: BorderSide(
                            color: isDark
                                ? Colors.white24
                                : const Color(0xFFCBD5E1),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        label: Text(
                          _tr('btn_copy'),
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 13),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 1,
                      child: FilledButton.icon(
                        onPressed: () =>
                            _copyPayslipText(context, forMessenger: true),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF2563EB),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.send_rounded, size: 18),
                        label: Text(
                          _tr('btn_telegram'),
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 13),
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

  Widget _buildMetricChip({
    required bool isDark,
    required String label,
    required String value,
    required IconData icon,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: accent.withValues(alpha: isDark ? 0.3 : 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: accent),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white70 : const Color(0xFF475569),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : const Color(0xFF0F172A),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRow({
    required bool isDark,
    required String title,
    required String subtitle,
    required String amount,
    required Color amountColor,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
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
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11,
                  color: isDark ? Colors.white60 : const Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
        Text(
          amount,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: amountColor,
          ),
        ),
      ],
    );
  }
}
