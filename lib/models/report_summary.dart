class PeriodReportSummary {
  final String periodKey;
  final String label;
  final int totalIncome;
  final int totalExpense;
  final int transactionCount;
  final int? openingBalance;
  final int? closingBalance;

  const PeriodReportSummary({
    required this.periodKey,
    required this.label,
    required this.totalIncome,
    required this.totalExpense,
    required this.transactionCount,
    this.openingBalance,
    this.closingBalance,
  });

  int get netChange => totalIncome - totalExpense;
}
