import 'package:flutter/foundation.dart';

import '../models/budget_item.dart';
import '../models/cash_category.dart';
import '../models/cash_transaction.dart';
import '../models/daily_balance.dart';
import '../models/debt_record.dart';
import '../models/report_summary.dart';
import '../services/backup_reminder_service.dart';
import '../services/database_helper.dart';
import '../theme/app_theme.dart';

class CashProvider extends ChangeNotifier {
  final DatabaseHelper _db;

  CashProvider({DatabaseHelper? db}) : _db = db ?? DatabaseHelper.instance;

  DateTime _selectedDate = DateTime.now();
  DailyBalance? _todayBalance;
  List<CashTransaction> _todayTransactions = [];
  List<CashTransaction> _allTransactions = [];
  List<PeriodReportSummary> _dailyReports = [];
  List<PeriodReportSummary> _monthlyReports = [];
  List<PeriodReportSummary> _yearlyReports = [];
  Map<CashCategory, int> _expenseByCategory = {};
  List<DebtRecord> _debts = [];
  List<BudgetItem> _budgets = [];

  String _profileName = 'Kas Pribadi';
  AppThemeType _themeType = AppThemeType.light;
  bool _largeTextMode = false;
  bool _hasCompletedInitialBalanceSetup = true;
  bool _hasCompletedOnboardingTour = true;
  bool _pinEnabled = false;
  String? _pinHash;
  bool _isLocked = false;
  bool _profileLoaded = false;
  bool _reminderEnabled = false;
  int _reminderHour = 20;
  int _reminderMinute = 0;
  bool _isLoading = false;

  DateTime get selectedDate => _selectedDate;
  DailyBalance? get todayBalance => _todayBalance;
  List<CashTransaction> get todayTransactions => _todayTransactions;
  List<CashTransaction> get allTransactions => _allTransactions;
  List<PeriodReportSummary> get dailyReports => _dailyReports;
  List<PeriodReportSummary> get monthlyReports => _monthlyReports;
  List<PeriodReportSummary> get yearlyReports => _yearlyReports;
  Map<CashCategory, int> get expenseByCategory => _expenseByCategory;
  List<DebtRecord> get debts => _debts;
  List<BudgetItem> get budgets => _budgets;
  List<BudgetItem> get budgetAlerts =>
      _budgets.where((b) => b.isWarning || b.isOverLimit).toList();

  String get profileName => _profileName;
  AppThemeType get themeType => _themeType;
  bool get largeTextMode => _largeTextMode;
  bool get pinEnabled => _pinEnabled;
  bool get isLocked => _isLocked;
  bool get reminderEnabled => _reminderEnabled;
  int get reminderHour => _reminderHour;
  int get reminderMinute => _reminderMinute;
  bool get isLoading => _isLoading;

  int get unpaidHutangTotal => _debts
      .where((d) => !d.isPaid && d.debtType == DebtType.hutang)
      .fold(0, (sum, d) => sum + d.amount);

  int get unpaidPiutangTotal => _debts
      .where((d) => !d.isPaid && d.debtType == DebtType.piutang)
      .fold(0, (sum, d) => sum + d.amount);

  int get unpaidDebtCount => _debts.where((d) => !d.isPaid).length;

  bool get shouldShowInitialBalancePrompt {
    if (_isLoading || _hasCompletedInitialBalanceSetup || _isLocked) {
      return false;
    }
    final balance = _todayBalance;
    if (balance == null) return false;
    return balance.openingBalance == 0 &&
        balance.closingBalance == 0 &&
        !balance.isManualOpening &&
        _allTransactions.isEmpty;
  }

  bool get shouldShowOnboardingTour {
    if (_isLoading || _hasCompletedOnboardingTour || _isLocked) {
      return false;
    }
    return true;
  }

  Future<void> loadAll() async {
    _isLoading = true;
    notifyListeners();

    await Future.wait([
      loadProfile(),
      loadDashboard(_selectedDate),
      loadHistory(),
      loadReports(),
      loadDebts(),
      loadBudgets(),
    ]);

    _isLoading = false;
    notifyListeners();
  }

  /// Dipanggil sekali saat aplikasi dibuka.
  Future<void> start() async {
    await loadAll();
    await _rescheduleReminder();
  }

  /// Alarm Android hilang bila aplikasi dihentikan paksa atau datanya berasal
  /// dari versi lama, jadi dipasang ulang dari setelan tersimpan.
  Future<void> _rescheduleReminder() async {
    if (!_reminderEnabled) return;
    try {
      await BackupReminderService.rescheduleDailyReminder(
        hour: _reminderHour,
        minute: _reminderMinute,
      );
    } catch (_) {
      // Aplikasi tetap bisa dipakai tanpa pengingat.
    }
  }

  Future<void> loadProfile() async {
    final saved = await _db.getSetting('profile_name');
    if (saved != null && saved.trim().isNotEmpty) {
      _profileName = saved.trim();
    } else {
      _profileName = 'Kas Pribadi';
    }
    final promptDone = await _db.getSetting('initial_balance_prompt_done');
    _hasCompletedInitialBalanceSetup = promptDone == 'true';

    final tourDone = await _db.getSetting('onboarding_tour_done');
    _hasCompletedOnboardingTour = tourDone == 'true';

    final savedTheme = await _db.getSetting('app_theme');
    _themeType = AppThemeType.fromDb(savedTheme);

    final largeTextFlag = await _db.getSetting('large_text_mode');
    _largeTextMode = largeTextFlag == 'true';

    final pinFlag = await _db.getSetting('pin_enabled');
    final savedPinHash = await _db.getSetting('pin_hash');
    _pinEnabled = pinFlag == 'true' && savedPinHash != null && savedPinHash.isNotEmpty;
    _pinHash = savedPinHash;
    // Kunci hanya saat aplikasi baru dibuka, bukan setiap data dimuat ulang.
    if (_pinEnabled && !_profileLoaded) {
      _isLocked = true;
    }
    _profileLoaded = true;

    final remFlag = await _db.getSetting('reminder_enabled');
    final remHour = int.tryParse(await _db.getSetting('reminder_hour') ?? '');
    final remMinute =
        int.tryParse(await _db.getSetting('reminder_minute') ?? '');
    _reminderEnabled = remFlag == 'true';
    _reminderHour = remHour ?? 20;
    _reminderMinute = remMinute ?? 0;
  }

  Future<void> setThemeType(AppThemeType type) async {
    _themeType = type;
    notifyListeners();
    await _db.setSetting('app_theme', type.dbValue);
  }

  Future<void> setLargeTextMode(bool enabled) async {
    _largeTextMode = enabled;
    notifyListeners();
    await _db.setSetting('large_text_mode', enabled ? 'true' : 'false');
  }

  Future<void> loadBudgets() async {
    _budgets = await _db.getBudgetsForMonth(DateTime.now());
  }

  Future<void> setBudget(CashCategory category, int monthlyLimit) async {
    await _db.setBudget(category, monthlyLimit);
    await loadBudgets();
    notifyListeners();
  }

  Future<void> deleteBudget(CashCategory category) async {
    await _db.deleteBudget(category);
    await loadBudgets();
    notifyListeners();
  }

  BudgetItem? getBudgetForCategory(CashCategory category) {
    for (final b in _budgets) {
      if (b.category == category) return b;
    }
    return null;
  }

  Future<void> setProfileName(String name) async {
    final clean = name.trim().isEmpty ? 'Kas Pribadi' : name.trim();
    await _db.setSetting('profile_name', clean);
    _profileName = clean;
    notifyListeners();
  }

  // --- PIN Lock ---

  Future<void> enablePin(String pin) async {
    final hash = BackupReminderService.hashPin(pin);
    await _db.setSetting('pin_hash', hash);
    await _db.setSetting('pin_enabled', 'true');
    _pinHash = hash;
    _pinEnabled = true;
    _isLocked = false;
    notifyListeners();
  }

  Future<void> disablePin() async {
    await _db.setSetting('pin_enabled', 'false');
    await _db.setSetting('pin_hash', '');
    _pinEnabled = false;
    _pinHash = null;
    _isLocked = false;
    notifyListeners();
  }

  bool verifyPin(String pin) {
    if (!_pinEnabled || _pinHash == null) return true;
    final ok = BackupReminderService.hashPin(pin) == _pinHash;
    if (ok) {
      _isLocked = false;
      notifyListeners();
    }
    return ok;
  }

  void lockApp() {
    if (_pinEnabled) {
      _isLocked = true;
      notifyListeners();
    }
  }

  // --- Daily Reminder ---

  Future<bool> setReminder({
    required bool enabled,
    required int hour,
    required int minute,
  }) async {
    _reminderHour = hour;
    _reminderMinute = minute;
    await _db.setSetting('reminder_hour', hour.toString());
    await _db.setSetting('reminder_minute', minute.toString());

    if (enabled) {
      final scheduled = await BackupReminderService.scheduleDailyReminder(
        hour: hour,
        minute: minute,
      );
      if (!scheduled) {
        _reminderEnabled = false;
        await _db.setSetting('reminder_enabled', 'false');
        notifyListeners();
        return false;
      }
      _reminderEnabled = true;
      await _db.setSetting('reminder_enabled', 'true');
      notifyListeners();
      return true;
    } else {
      await BackupReminderService.cancelDailyReminder();
      _reminderEnabled = false;
      await _db.setSetting('reminder_enabled', 'false');
      notifyListeners();
      return true;
    }
  }

  // --- Backup & Restore ---

  Future<String?> backupDatabase() async {
    return BackupReminderService.backupDatabase(_db);
  }

  Future<bool> restoreDatabase() async {
    // PIN milik perangkat ini tidak boleh diganti isi backup: pengguna bisa
    // terkunci oleh PIN lama yang sudah dilupakan.
    final pinHash = _pinEnabled ? _pinHash : null;
    final restored = await BackupReminderService.restoreDatabase(_db);
    if (restored) {
      if (pinHash != null) {
        await _db.setSetting('pin_hash', pinHash);
        await _db.setSetting('pin_enabled', 'true');
      }
      await loadAll();
      // Setelan pengingat ikut dipulihkan; samakan alarm sistemnya.
      await setReminder(
        enabled: _reminderEnabled,
        hour: _reminderHour,
        minute: _reminderMinute,
      );
    }
    return restored;
  }

  // --- Initial Balance Prompt ---

  Future<void> completeInitialBalanceSetup(int amount) async {
    await _db.setOpeningBalance(DateTime.now(), amount);
    await _db.setSetting('initial_balance_prompt_done', 'true');
    _hasCompletedInitialBalanceSetup = true;
    await loadAll();
  }

  Future<void> skipInitialBalanceSetup() async {
    await _db.setSetting('initial_balance_prompt_done', 'true');
    _hasCompletedInitialBalanceSetup = true;
    notifyListeners();
  }

  Future<void> completeOnboardingTour() async {
    await _db.setSetting('onboarding_tour_done', 'true');
    _hasCompletedOnboardingTour = true;
    notifyListeners();
  }

  Future<void> clearAllData() async {
    await _db.clearAllData();
    await _db.setSetting('initial_balance_prompt_done', 'false');
    _hasCompletedInitialBalanceSetup = false;
    await loadAll();
  }

  // --- Dashboard / History / Reports ---

  Future<void> selectDate(DateTime date) async {
    _selectedDate = DateTime(date.year, date.month, date.day);
    await loadDashboard(_selectedDate);
    notifyListeners();
  }

  Future<void> loadDashboard(DateTime date) async {
    final dayStart = DateTime(date.year, date.month, date.day);
    final dayEnd = DateTime(date.year, date.month, date.day, 23, 59, 59, 999);

    _todayBalance = await _db.getDailyBalanceSummary(date);
    _todayTransactions = await _db.getTransactions(start: dayStart, end: dayEnd);
  }

  Future<void> loadHistory({
    DateTime? start,
    DateTime? end,
    TransactionType? type,
    CashCategory? category,
    String? query,
  }) async {
    _allTransactions = await _db.getTransactions(
      start: start,
      end: end,
      type: type,
      category: category,
      query: query,
    );
    notifyListeners();
  }

  Future<void> loadReports() async {
    _dailyReports = await _db.getDailyReports();
    _monthlyReports = await _db.getMonthlyReports();
    _yearlyReports = await _db.getYearlyReports();
    _expenseByCategory = await _db.getExpenseTotalsByCategory();
  }

  Future<void> loadDebts() async {
    _debts = await _db.getDebts();
  }

  Future<void> addTransaction(
    CashTransaction tx, {
    DebtType? debtType,
    String? debtPersonName,
  }) async {
    if (debtType == null) {
      await _db.insertTransaction(tx);
    } else {
      await _db.insertTransactionWithDebt(
        tx,
        DebtRecord(
          debtType: debtType,
          personName: debtPersonName ?? 'Teman',
          amount: tx.amount,
          description: tx.description,
          createdAt: tx.transactionAt,
        ),
      );
    }
    await loadAll();
  }

  Future<void> updateTransaction(CashTransaction tx) async {
    await _db.updateTransaction(tx);
    await loadAll();
  }

  Future<void> deleteTransaction(int id) async {
    await _db.deleteTransaction(id);
    await loadAll();
  }

  Future<void> setOpeningBalance(DateTime date, int amount) async {
    await _db.setOpeningBalance(date, amount);
    await loadAll();
  }

  // --- Debt Management ---

  Future<void> addDebt(DebtRecord debt, {bool recordTransaction = false}) async {
    if (!recordTransaction) {
      await _db.insertDebt(debt);
    } else {
      final type = debt.debtType == DebtType.hutang
          ? TransactionType.income
          : TransactionType.expense;
      await _db.insertTransactionWithDebt(
        CashTransaction(
          type: type,
          amount: debt.amount,
          category: CashCategory.hutangPiutang,
          description: debt.description.isNotEmpty
              ? debt.description
              : '${debt.debtType == DebtType.hutang ? "Pinjam dari" : "Dipinjam"} ${debt.personName}',
          transactionAt: debt.createdAt,
        ),
        debt,
      );
    }
    await loadAll();
  }

  Future<void> markDebtPaid(
    DebtRecord debt, {
    bool createSettlementTransaction = true,
  }) async {
    if (debt.id == null || debt.isPaid) return;

    final now = DateTime.now();
    CashTransaction? settlement;
    if (createSettlementTransaction) {
      // Paying my hutang -> EXPENSE; friend paying my piutang -> INCOME
      final txType = debt.debtType == DebtType.hutang
          ? TransactionType.expense
          : TransactionType.income;
      settlement = CashTransaction(
        type: txType,
        amount: debt.amount,
        category: CashCategory.hutangPiutang,
        description: debt.debtType == DebtType.hutang
            ? 'Pelunasan hutang ke ${debt.personName}'
            : 'Pelunasan piutang dari ${debt.personName}',
        transactionAt: now,
      );
    }

    await _db.settleDebt(debt.id!, paidAt: now, settlement: settlement);
    await loadAll();
  }

  Future<void> deleteDebt(int id) async {
    await _db.deleteDebt(id);
    await loadAll();
  }
}
