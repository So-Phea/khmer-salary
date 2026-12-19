import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/finance_model.dart';
import '../models/payroll_model.dart';
import '../services/localization_service.dart';

enum _FinanceFilter { all, income, expense }

class FinanceScreen extends StatefulWidget {
  final List<FinanceTransaction> transactions;
  final SalaryConfig salaryConfig;
  final AppLanguage language;
  final ValueChanged<FinanceTransaction> onSaveTransaction;
  final ValueChanged<String> onDeleteTransaction;
  final VoidCallback? onClearMonthTransactions;

  const FinanceScreen({
    super.key,
    required this.transactions,
    required this.salaryConfig,
    required this.language,
    required this.onSaveTransaction,
    required this.onDeleteTransaction,
    this.onClearMonthTransactions,
  });

  @override
  State<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends State<FinanceScreen> {
  DateTime _currentMonth = DateTime(DateTime.now().year, DateTime.now().month);
  _FinanceFilter _filter = _FinanceFilter.all;
  String _displayCurrency = 'KRW';

  String _tr(String key, [Map<String, String>? params]) =>
      LocalizationService.tr(widget.language, key, params);

  String _monthTitle() {
    final m = _currentMonth.month;
    final y = _currentMonth.year;
    if (widget.language == AppLanguage.korean) {
      return '$y년 $m월';
    } else if (widget.language == AppLanguage.english) {
      const en = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec'
      ];
      return '${en[m - 1]} $y';
    }
    const kh = [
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
    return 'ខែ${kh[m - 1]} $y';
  }

  List<FinanceTransaction> get _monthTransactions {
    final list = widget.transactions
        .where((t) =>
            t.date.year == _currentMonth.year &&
            t.date.month == _currentMonth.month)
        .toList();
    list.sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  List<FinanceTransaction> get _filteredTransactions {
    final list = _monthTransactions;
    if (_filter == _FinanceFilter.income) {
      return list.where((t) => t.type == TransactionType.income).toList();
    }
    if (_filter == _FinanceFilter.expense) {
      return list.where((t) => t.type == TransactionType.expense).toList();
    }
    return list;
  }

  void _changeMonth(int delta) {
    HapticFeedback.selectionClick();
    setState(() {
      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month + delta);
    });
  }

  void _openTransactionSheet({
    FinanceTransaction? existing,
    TransactionType initialType = TransactionType.expense,
  }) {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _TransactionFormSheet(
        existing: existing,
        initialType: existing?.type ?? initialType,
        initialDate: existing?.date ??
            DateTime(
              _currentMonth.year,
              _currentMonth.month,
              math.min(
                DateTime.now().day,
                DateTime(_currentMonth.year, _currentMonth.month + 1, 0).day,
              ),
            ),
        salaryConfig: widget.salaryConfig,
        language: widget.language,
        onSave: widget.onSaveTransaction,
        onDelete: existing != null
            ? () => widget.onDeleteTransaction(existing.id)
            : null,
      ),
    );
  }

  void _confirmDelete(FinanceTransaction tx) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(_tr('btn_delete')),
        content: Text(_tr('fin_confirm_delete')),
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
              widget.onDeleteTransaction(tx.id);
            },
            child: Text(_tr('btn_delete')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final monthTx = _monthTransactions;
    final visibleTx = _filteredTransactions;

    double totalIncomeWon = 0;
    double totalExpenseWon = 0;
    final expenseByCatWon = <FinanceCategory, double>{};

    for (final tx in monthTx) {
      final won = tx.amountInKrw(widget.salaryConfig);
      if (tx.type == TransactionType.income) {
        totalIncomeWon += won;
      } else {
        totalExpenseWon += won;
        expenseByCatWon[tx.category] =
            (expenseByCatWon[tx.category] ?? 0) + won;
      }
    }

    final balanceWon = totalIncomeWon - totalExpenseWon;
    final displayBalance =
        widget.salaryConfig.fromKrw(balanceWon, _displayCurrency);
    final displayIncome =
        widget.salaryConfig.fromKrw(totalIncomeWon, _displayCurrency);
    final displayExpense =
        widget.salaryConfig.fromKrw(totalExpenseWon, _displayCurrency);

    final sortedExpenseCats = expenseByCatWon.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF0B1120) : const Color(0xFFF1F5F9),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // 1. Header & Month Switcher
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF059669), Color(0xFF0D9488)],
                        ),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(
                        Icons.account_balance_wallet_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _tr('fin_title'),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            _tr('fin_subtitle'),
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
                    // Month Picker Pill
                    Container(
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E293B) : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color:
                              isDark ? Colors.white10 : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            onPressed: () => _changeMonth(-1),
                            icon: const Icon(Icons.chevron_left_rounded,
                                size: 20),
                            visualDensity: VisualDensity.compact,
                          ),
                          Text(
                            _monthTitle(),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? Colors.white
                                  : const Color(0xFF0F172A),
                            ),
                          ),
                          IconButton(
                            onPressed: () => _changeMonth(1),
                            icon: const Icon(Icons.chevron_right_rounded,
                                size: 20),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 2. Hero Monthly Balance Card
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: balanceWon >= 0
                          ? const [
                              Color(0xFF064E3B),
                              Color(0xFF047857),
                              Color(0xFF0F766E),
                            ]
                          : const [
                              Color(0xFF7F1D1D),
                              Color(0xFFB91C1C),
                              Color(0xFF991B1B),
                            ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: (balanceWon >= 0
                                ? const Color(0xFF059669)
                                : const Color(0xFFDC2626))
                            .withValues(alpha: 0.28),
                        blurRadius: 16,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _tr('fin_monthly_balance'),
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
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: AppCurrency.supported.map((code) {
                                final active = _displayCurrency == code;
                                return GestureDetector(
                                  onTap: () =>
                                      setState(() => _displayCurrency = code),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 160),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: active
                                          ? Colors.white
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      AppCurrency.symbol(code),
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w900,
                                        color: active
                                            ? const Color(0xFF064E3B)
                                            : Colors.white70,
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        AppCurrency.format(displayBalance, _displayCurrency),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      // Multi-currency conversion badges
                      Wrap(
                        spacing: 6,
                        runSpacing: 5,
                        children: AppCurrency.supported
                            .where((c) => c != _displayCurrency)
                            .map((code) {
                          final val =
                              widget.salaryConfig.fromKrw(balanceWon, code);
                          return Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${AppCurrency.flag(code)} ${AppCurrency.format(val, code)}',
                              style: const TextStyle(
                                color: Color(0xFFFDE68A),
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                      // Income vs Expense Strip
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 11),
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
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF10B981)
                                          .withValues(alpha: 0.28),
                                      borderRadius: BorderRadius.circular(9),
                                    ),
                                    child: const Icon(
                                      Icons.arrow_downward_rounded,
                                      size: 16,
                                      color: Color(0xFF6EE7B7),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _tr('fin_total_income'),
                                          style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          AppCurrency.format(
                                              displayIncome, _displayCurrency),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Color(0xFF6EE7B7),
                                            fontSize: 14,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                                width: 1, height: 32, color: Colors.white24),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEF4444)
                                          .withValues(alpha: 0.28),
                                      borderRadius: BorderRadius.circular(9),
                                    ),
                                    child: const Icon(
                                      Icons.arrow_upward_rounded,
                                      size: 16,
                                      color: Color(0xFFFCA5A5),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _tr('fin_total_expense'),
                                          style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Text(
                                          AppCurrency.format(
                                              displayExpense, _displayCurrency),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Color(0xFFFCA5A5),
                                            fontSize: 14,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // 3. Quick Add Income / Add Expense Buttons
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _openTransactionSheet(
                          initialType: TransactionType.income,
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.add_circle_outline_rounded,
                            size: 18),
                        label: Text(
                          _tr('fin_add_income'),
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 13),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _openTransactionSheet(
                          initialType: TransactionType.expense,
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFDC2626),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.remove_circle_outline_rounded,
                            size: 18),
                        label: Text(
                          _tr('fin_add_expense'),
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 13),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 4. Category Spending Breakdown (when expenses exist)
            if (sortedExpenseCats.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E293B) : Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color:
                            isDark ? Colors.white10 : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _tr('fin_expense_breakdown'),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color:
                                isDark ? Colors.white : const Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 10),
                        ...sortedExpenseCats.take(5).map((entry) {
                          final ratio = totalExpenseWon > 0
                              ? (entry.value / totalExpenseWon)
                              : 0.0;
                          final pct = (ratio * 100).round();
                          final dispVal = widget.salaryConfig
                              .fromKrw(entry.value, _displayCurrency);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Icon(entry.key.icon,
                                        size: 15, color: entry.key.color),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        _tr(entry.key.trKey),
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: isDark
                                              ? Colors.white
                                              : const Color(0xFF1E293B),
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${AppCurrency.format(dispVal, _displayCurrency)} ($pct%)',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: entry.key.color,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    value: ratio.clamp(0.0, 1.0),
                                    minHeight: 6,
                                    backgroundColor: isDark
                                        ? Colors.white10
                                        : const Color(0xFFF1F5F9),
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                        entry.key.color),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
              ),

            // 5. Filter Tabs
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  children: [
                    _buildFilterChip(_FinanceFilter.all,
                        '${_tr('filter_all')} (${monthTx.length})'),
                    const SizedBox(width: 6),
                    _buildFilterChip(
                        _FinanceFilter.income, _tr('fin_income_label')),
                    const SizedBox(width: 6),
                    _buildFilterChip(
                        _FinanceFilter.expense, _tr('fin_expense_label')),
                  ],
                ),
              ),
            ),

            // 6. Transaction List or Empty State
            if (visibleTx.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 24, vertical: 36),
                  child: Column(
                    children: [
                      Icon(
                        Icons.receipt_long_rounded,
                        size: 52,
                        color:
                            isDark ? Colors.white24 : const Color(0xFFCBD5E1),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _tr('fin_empty_title'),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: isDark
                              ? Colors.white70
                              : const Color(0xFF475569),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _tr('fin_empty_subtitle'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark
                              ? Colors.white38
                              : const Color(0xFF94A3B8),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 90),
                sliver: SliverList.builder(
                  itemCount: visibleTx.length,
                  itemBuilder: (ctx, i) {
                    final tx = visibleTx[i];
                    final isInc = tx.type == TransactionType.income;
                    final wonAmt = tx.amountInKrw(widget.salaryConfig);
                    final convertedDisp = widget.salaryConfig
                        .fromKrw(wonAmt, _displayCurrency);
                    final dateLabel =
                        '${tx.date.year}-${tx.date.month.toString().padLeft(2, '0')}-${tx.date.day.toString().padLeft(2, '0')}';

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Dismissible(
                        key: ValueKey(tx.id),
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
                        onDismissed: (_) => widget.onDeleteTransaction(tx.id),
                        child: InkWell(
                          onTap: () => _openTransactionSheet(existing: tx),
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 11),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF1E293B)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isDark
                                    ? Colors.white10
                                    : const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: tx.category.color
                                        .withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(tx.category.icon,
                                      color: tx.category.color, size: 21),
                                ),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        tx.note.isNotEmpty
                                            ? tx.note
                                            : _tr(tx.category.trKey),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                          color: isDark
                                              ? Colors.white
                                              : const Color(0xFF0F172A),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${_tr(tx.category.trKey)} • $dateLabel',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: isDark
                                              ? Colors.white54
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
                                      '${isInc ? '+' : '-'}${tx.formattedAmount}',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w900,
                                        color: isInc
                                            ? const Color(0xFF059669)
                                            : const Color(0xFFDC2626),
                                      ),
                                    ),
                                    if (tx.currency != _displayCurrency)
                                      Text(
                                        '≈ ${AppCurrency.format(convertedDisp, _displayCurrency)}',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                          color: isDark
                                              ? Colors.white54
                                              : const Color(0xFF64748B),
                                        ),
                                      ),
                                  ],
                                ),
                                IconButton(
                                  onPressed: () => _confirmDelete(tx),
                                  icon: Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                    color: isDark
                                        ? Colors.white38
                                        : const Color(0xFF94A3B8),
                                  ),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(_FinanceFilter f, String label) {
    final active = _filter == f;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: active ? Colors.white : null,
        ),
      ),
      selected: active,
      selectedColor: const Color(0xFF059669),
      onSelected: (_) => setState(() => _filter = f),
    );
  }
}

class _TransactionFormSheet extends StatefulWidget {
  final FinanceTransaction? existing;
  final TransactionType initialType;
  final DateTime initialDate;
  final SalaryConfig salaryConfig;
  final AppLanguage language;
  final ValueChanged<FinanceTransaction> onSave;
  final VoidCallback? onDelete;

  const _TransactionFormSheet({
    this.existing,
    required this.initialType,
    required this.initialDate,
    required this.salaryConfig,
    required this.language,
    required this.onSave,
    this.onDelete,
  });

  @override
  State<_TransactionFormSheet> createState() => _TransactionFormSheetState();
}

class _TransactionFormSheetState extends State<_TransactionFormSheet> {
  late TransactionType _type;
  late FinanceCategory _category;
  late String _currency;
  late DateTime _date;
  late TextEditingController _amountCtrl;
  late TextEditingController _noteCtrl;

  String _tr(String key) => LocalizationService.tr(widget.language, key);

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    _type = ex?.type ?? widget.initialType;
    _category = ex?.category ??
        (_type == TransactionType.income
            ? FinanceCategory.salary
            : FinanceCategory.food);
    _currency = ex?.currency ?? widget.salaryConfig.salaryCurrency;
    _date = ex?.date ?? widget.initialDate;
    _amountCtrl = TextEditingController(
      text: ex != null
          ? (ex.currency == 'USD'
              ? ex.amount.toStringAsFixed(2)
              : ex.amount.round().toString())
          : '',
    );
    _noteCtrl = TextEditingController(text: ex?.note ?? '');
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() => _date = picked);
    }
  }

  void _save() {
    final raw = _amountCtrl.text.trim().replaceAll(',', '');
    final amount = double.tryParse(raw);
    if (amount == null || amount <= 0) return;
    HapticFeedback.mediumImpact();
    final tx = FinanceTransaction(
      id: widget.existing?.id ?? 'tx_${DateTime.now().millisecondsSinceEpoch}',
      type: _type,
      category: _category,
      amount: amount,
      currency: _currency,
      date: _date,
      note: _noteCtrl.text.trim(),
    );
    Navigator.pop(context);
    widget.onSave(tx);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mq = MediaQuery.of(context);
    final bottomInset = math.max(
      math.max(mq.padding.bottom, mq.viewPadding.bottom),
      mq.viewInsets.bottom,
    );
    final categories = FinanceCategoryExt.forType(_type);
    final isInc = _type == TransactionType.income;
    final accent = isInc ? const Color(0xFF059669) : const Color(0xFFDC2626);
    final dateStr =
        '${_date.year}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}';

    return Container(
      constraints: BoxConstraints(maxHeight: mq.size.height * 0.90),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 16, 6),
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
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.existing == null
                            ? (isInc
                                ? _tr('fin_add_income')
                                : _tr('fin_add_expense'))
                            : _tr('fin_edit_tx'),
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w900,
                          color:
                              isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                      ),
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
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Income / Expense Switcher
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () {
                            setState(() {
                              _type = TransactionType.income;
                              if (!_category.isIncome) {
                                _category = FinanceCategory.salary;
                              }
                            });
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: isInc
                                ? const Color(0xFF059669)
                                : (isDark
                                    ? const Color(0xFF1E293B)
                                    : const Color(0xFFF1F5F9)),
                            foregroundColor: isInc
                                ? Colors.white
                                : (isDark
                                    ? Colors.white60
                                    : const Color(0xFF475569)),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                          icon: const Icon(Icons.arrow_downward_rounded,
                              size: 16),
                          label: Text(_tr('fin_income_label'),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () {
                            setState(() {
                              _type = TransactionType.expense;
                              if (_category.isIncome) {
                                _category = FinanceCategory.food;
                              }
                            });
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: !isInc
                                ? const Color(0xFFDC2626)
                                : (isDark
                                    ? const Color(0xFF1E293B)
                                    : const Color(0xFFF1F5F9)),
                            foregroundColor: !isInc
                                ? Colors.white
                                : (isDark
                                    ? Colors.white60
                                    : const Color(0xFF475569)),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                          icon:
                              const Icon(Icons.arrow_upward_rounded, size: 16),
                          label: Text(_tr('fin_expense_label'),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Multi-Currency Picker
                  Row(
                    children: AppCurrency.supported.map((code) {
                      final active = _currency == code;
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: InkWell(
                            onTap: () => setState(() => _currency = code),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: active
                                    ? accent
                                    : (isDark
                                        ? const Color(0xFF1E293B)
                                        : const Color(0xFFF1F5F9)),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '${AppCurrency.flag(code)} ${AppCurrency.symbol(code)}',
                                style: TextStyle(
                                  fontSize: 12,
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
                  const SizedBox(height: 12),

                  // Amount Field
                  TextField(
                    controller: _amountCtrl,
                    autofocus: widget.existing == null,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: accent,
                    ),
                    decoration: InputDecoration(
                      labelText:
                          '${_tr('amount_hint')} (${AppCurrency.symbol(_currency)} $_currency)',
                      prefixIcon: Icon(Icons.payments_rounded, color: accent),
                      filled: true,
                      fillColor: isDark
                          ? const Color(0xFF1E293B)
                          : const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Category Grid
                  Text(
                    _tr('fin_select_category'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white70 : const Color(0xFF475569),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: categories.map((cat) {
                      final selected = _category == cat;
                      return ChoiceChip(
                        avatar: Icon(
                          cat.icon,
                          size: 16,
                          color: selected ? Colors.white : cat.color,
                        ),
                        label: Text(
                          _tr(cat.trKey),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: selected ? Colors.white : null,
                          ),
                        ),
                        selected: selected,
                        selectedColor: cat.color,
                        onSelected: (_) => setState(() => _category = cat),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),

                  // Date Picker & Note
                  OutlinedButton.icon(
                    onPressed: _pickDate,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.calendar_today_rounded, size: 17),
                    label: Text('${_tr('date_label')}: $dateStr',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _noteCtrl,
                    decoration: InputDecoration(
                      labelText: _tr('note_label'),
                      hintText: _tr('fin_note_hint'),
                      prefixIcon: const Icon(Icons.notes_rounded, size: 20),
                      filled: true,
                      fillColor: isDark
                          ? const Color(0xFF1E293B)
                          : const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Pinned SafeArea Bottom Action Bar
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
            ),
            padding: EdgeInsets.fromLTRB(18, 12, 18, bottomInset + 14),
            child: Row(
              children: [
                if (widget.existing != null && widget.onDelete != null) ...[
                  Expanded(
                    flex: 2,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        widget.onDelete?.call();
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFDC2626),
                        side: const BorderSide(
                            color: Color(0xFFDC2626), width: 1.4),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                      ),
                      icon: const Icon(Icons.delete_outline_rounded, size: 19),
                      label: Text(_tr('btn_delete'),
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  flex: 3,
                  child: FilledButton.icon(
                    onPressed: _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                    ),
                    icon: const Icon(Icons.check_circle_rounded),
                    label: Text(
                      _tr('btn_save'),
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800),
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
}
