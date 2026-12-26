import 'cash_category.dart';

class BudgetItem {
  final CashCategory category;
  final int monthlyLimit;
  final int spentThisMonth;

  const BudgetItem({
    required this.category,
    required this.monthlyLimit,
    required this.spentThisMonth,
  });

  double get ratio =>
      monthlyLimit <= 0 ? 0.0 : (spentThisMonth / monthlyLimit).clamp(0.0, 9.99);

  int get percentage => (ratio * 100).round();

  int get remaining => monthlyLimit - spentThisMonth;

  bool get isWarning => ratio >= 0.8 && ratio < 1.0;

  bool get isOverLimit => ratio >= 1.0;
}
