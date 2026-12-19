import 'package:flutter/material.dart';
import 'payroll_model.dart';

enum TransactionType {
  income,
  expense,
}

enum FinanceCategory {
  // Income categories
  salary,
  bonus,
  sideJob,
  otherIncome,
  // Expense categories
  food,
  remittance,
  housing,
  transport,
  shopping,
  phoneInternet,
  health,
  otherExpense,
}

extension FinanceCategoryExt on FinanceCategory {
  bool get isIncome =>
      this == FinanceCategory.salary ||
      this == FinanceCategory.bonus ||
      this == FinanceCategory.sideJob ||
      this == FinanceCategory.otherIncome;

  String get trKey => 'fin_cat_$name';

  IconData get icon {
    switch (this) {
      case FinanceCategory.salary:
        return Icons.payments_rounded;
      case FinanceCategory.bonus:
        return Icons.card_giftcard_rounded;
      case FinanceCategory.sideJob:
        return Icons.work_outline_rounded;
      case FinanceCategory.otherIncome:
        return Icons.add_chart_rounded;
      case FinanceCategory.food:
        return Icons.restaurant_rounded;
      case FinanceCategory.remittance:
        return Icons.send_to_mobile_rounded;
      case FinanceCategory.housing:
        return Icons.home_rounded;
      case FinanceCategory.transport:
        return Icons.directions_bus_rounded;
      case FinanceCategory.shopping:
        return Icons.shopping_bag_rounded;
      case FinanceCategory.phoneInternet:
        return Icons.wifi_rounded;
      case FinanceCategory.health:
        return Icons.medical_services_rounded;
      case FinanceCategory.otherExpense:
        return Icons.receipt_long_rounded;
    }
  }

  Color get color {
    switch (this) {
      case FinanceCategory.salary:
        return const Color(0xFF059669);
      case FinanceCategory.bonus:
        return const Color(0xFF0D9488);
      case FinanceCategory.sideJob:
        return const Color(0xFF2563EB);
      case FinanceCategory.otherIncome:
        return const Color(0xFF10B981);
      case FinanceCategory.food:
        return const Color(0xFFF59E0B);
      case FinanceCategory.remittance:
        return const Color(0xFF7C3AED);
      case FinanceCategory.housing:
        return const Color(0xFFDC2626);
      case FinanceCategory.transport:
        return const Color(0xFF0284C7);
      case FinanceCategory.shopping:
        return const Color(0xFFEC4899);
      case FinanceCategory.phoneInternet:
        return const Color(0xFF6366F1);
      case FinanceCategory.health:
        return const Color(0xFFEF4444);
      case FinanceCategory.otherExpense:
        return const Color(0xFF64748B);
    }
  }

  static List<FinanceCategory> forType(TransactionType type) {
    return FinanceCategory.values
        .where((c) => type == TransactionType.income ? c.isIncome : !c.isIncome)
        .toList();
  }
}

class FinanceTransaction {
  final String id;
  final TransactionType type;
  final FinanceCategory category;
  final double amount;
  final String currency; // 'KRW', 'USD', 'KHR', 'THB'
  final DateTime date;
  final String note;

  const FinanceTransaction({
    required this.id,
    required this.type,
    required this.category,
    required this.amount,
    this.currency = 'KRW',
    required this.date,
    this.note = '',
  });

  double amountInKrw(SalaryConfig config) => config.toKrw(amount, currency);

  String get formattedAmount => AppCurrency.format(amount, currency);

  FinanceTransaction copyWith({
    String? id,
    TransactionType? type,
    FinanceCategory? category,
    double? amount,
    String? currency,
    DateTime? date,
    String? note,
  }) {
    return FinanceTransaction(
      id: id ?? this.id,
      type: type ?? this.type,
      category: category ?? this.category,
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      date: date ?? this.date,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'category': category.name,
        'amount': amount,
        'currency': currency,
        'date': date.toIso8601String(),
        'note': note,
      };

  factory FinanceTransaction.fromJson(Map<String, dynamic> json) {
    final typeStr = json['type']?.toString() ?? 'expense';
    final type = TransactionType.values.firstWhere(
      (e) => e.name == typeStr,
      orElse: () => TransactionType.expense,
    );
    final catStr = json['category']?.toString() ??
        (type == TransactionType.income ? 'salary' : 'food');
    final category = FinanceCategory.values.firstWhere(
      (e) => e.name == catStr,
      orElse: () => type == TransactionType.income
          ? FinanceCategory.otherIncome
          : FinanceCategory.otherExpense,
    );
    return FinanceTransaction(
      id: json['id']?.toString() ??
          'tx_${DateTime.now().millisecondsSinceEpoch}',
      type: type,
      category: category,
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      currency: json['currency']?.toString().toUpperCase() ?? 'KRW',
      date: DateTime.tryParse(json['date']?.toString() ?? '') ?? DateTime.now(),
      note: json['note']?.toString() ?? '',
    );
  }
}
