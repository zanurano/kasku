class DailyBalance {
  final String dateKey;
  final int openingBalance;
  final int totalIncome;
  final int totalExpense;
  final bool isManualOpening;

  const DailyBalance({
    required this.dateKey,
    required this.openingBalance,
    required this.totalIncome,
    required this.totalExpense,
    required this.isManualOpening,
  });

  int get netChange => totalIncome - totalExpense;

  int get closingBalance => openingBalance + netChange;
}
