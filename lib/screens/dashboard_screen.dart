import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/cash_transaction.dart';
import '../providers/cash_provider.dart';
import '../services/tts_pdf_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/command_input_sheet.dart';
import '../widgets/transaction_tile.dart';
import 'budgets_screen.dart';
import 'debts_screen.dart';

class DashboardScreen extends StatelessWidget {
  final GlobalKey? bacakanKey;

  const DashboardScreen({super.key, this.bacakanKey});

  Future<void> _pickDate(BuildContext context, CashProvider provider) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: provider.selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      await provider.selectDate(picked);
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    CashProvider provider,
    CashTransaction tx,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Transaksi?'),
        content: Text(
          'Hapus "${tx.description}" (${AppFormatters.formatRupiah(tx.amount)})?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true && tx.id != null) {
      await provider.deleteTransaction(tx.id!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppThemes.paletteOf(context);
    final provider = context.watch<CashProvider>();
    final balance = provider.todayBalance;
    final transactions = provider.todayTransactions;

    return RefreshIndicator(
      onRefresh: provider.loadAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
        children: [
          // Date Navigation Bar
          Row(
            children: [
              IconButton(
                onPressed: () => provider.selectDate(
                  provider.selectedDate.subtract(const Duration(days: 1)),
                ),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: InkWell(
                  onTap: () => _pickDate(context, provider),
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.calendar_today, size: 16),
                        const SizedBox(width: 8),
                        Text(
                          AppFormatters.formatDateOnly(provider.selectedDate),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              IconButton(
                onPressed: () => provider.selectDate(
                  provider.selectedDate.add(const Duration(days: 1)),
                ),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Balance Card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: palette.cardGradient,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: palette.cardGradient.colors.first.withOpacity(0.28),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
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
                      'Saldo Akhir Hari Ini',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    Material(
                      key: bacakanKey,
                      color: Colors.white,
                      elevation: 3,
                      shadowColor: Colors.black26,
                      borderRadius: BorderRadius.circular(24),
                      child: InkWell(
                        onTap: () async {
                          if (balance == null) return;
                          final speech = TtsPdfService.buildDailySummarySpeech(
                            dateLabel: AppFormatters.formatDateOnly(
                              provider.selectedDate,
                            ),
                            balance: balance,
                          );
                          final ok = await TtsPdfService.speak(speech);
                          if (!ok && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Suara pembaca (TTS) Bahasa Indonesia belum tersedia di perangkat ini.',
                                ),
                              ),
                            );
                          }
                        },
                        borderRadius: BorderRadius.circular(24),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.volume_up_rounded,
                                color: palette.cardGradient.colors.first,
                                size: 16,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'Bacakan',
                                style: TextStyle(
                                  color: palette.cardGradient.colors.first,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  balance != null
                      ? AppFormatters.formatRupiah(balance.closingBalance)
                      : 'Rp 0',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              balance?.isManualOpening == true
                                  ? 'Saldo Awal (Manual)'
                                  : 'Saldo Awal (Otomatis)',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                              ),
                            ),
                            Text(
                              balance != null
                                  ? AppFormatters.formatRupiah(
                                      balance.openingBalance,
                                    )
                                  : 'Rp 0',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => CommandInputSheet.show(
                          context,
                          initialCommandText: 'ganti saldo awal menjadi ',
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                          backgroundColor: Colors.white.withOpacity(0.18),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                        ),
                        icon: const Icon(Icons.edit, size: 14),
                        label: const Text('Ubah', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _MetricBox(
                        label: 'Pemasukan',
                        value: AppFormatters.formatRupiah(
                          balance?.totalIncome ?? 0,
                        ),
                        icon: Icons.arrow_downward_rounded,
                        iconColor: const Color(0xFF86EFAC),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MetricBox(
                        label: 'Pengeluaran',
                        value: AppFormatters.formatRupiah(
                          balance?.totalExpense ?? 0,
                        ),
                        icon: Icons.arrow_upward_rounded,
                        iconColor: const Color(0xFFFCA5A5),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Selisih Hari Ini',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    Text(
                      AppFormatters.formatRupiah(
                        balance?.netChange ?? 0,
                        withSign: true,
                      ),
                      style: TextStyle(
                        color: (balance?.netChange ?? 0) >= 0
                            ? const Color(0xFF86EFAC)
                            : const Color(0xFFFCA5A5),
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Quick Input Buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => CommandInputSheet.show(
                    context,
                    startWithVoice: false,
                  ),
                  icon: const Icon(Icons.keyboard_rounded),
                  label: const Text('Ketik Transaksi'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => CommandInputSheet.show(
                    context,
                    startWithVoice: true,
                  ),
                  icon: const Icon(Icons.mic_rounded),
                  label: const Text('Suara (Voice)'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Budget Early-Warning Banner
          if (provider.budgetAlerts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: InkWell(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const BudgetsScreen()),
                ),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: provider.budgetAlerts.any((b) => b.isOverLimit)
                        ? palette.expenseBg
                        : Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: provider.budgetAlerts.any((b) => b.isOverLimit)
                          ? palette.expenseColor.withOpacity(0.4)
                          : Colors.orange.shade300,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: provider.budgetAlerts.any((b) => b.isOverLimit)
                            ? palette.expenseColor
                            : Colors.orange.shade800,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              provider.budgetAlerts.any((b) => b.isOverLimit)
                                  ? 'Peringatan Anggaran Melewati Batas!'
                                  : 'Anggaran Mendekati Batas (≥80%)',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12.5,
                                color: provider.budgetAlerts
                                        .any((b) => b.isOverLimit)
                                    ? palette.expenseColor
                                    : Colors.orange.shade900,
                              ),
                            ),
                            Text(
                              provider.budgetAlerts
                                  .take(2)
                                  .map((b) =>
                                      '${b.category.label} ${b.percentage}%')
                                  .join(' • '),
                              style: TextStyle(
                                fontSize: 11.5,
                                color: provider.budgetAlerts
                                        .any((b) => b.isOverLimit)
                                    ? palette.expenseColor
                                    : Colors.orange.shade900,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                ),
              ),
            ),

          // Hutang & Piutang Quick Card
          if (provider.unpaidDebtCount > 0 || provider.debts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: InkWell(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const DebtsScreen()),
                ),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardTheme.color,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: palette.cardBorder),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.swap_horiz_rounded,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Hutang & Piutang (${provider.unpaidDebtCount} aktif)',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              'Piutang: ${AppFormatters.formatRupiah(provider.unpaidPiutangTotal)} • Hutang: ${AppFormatters.formatRupiah(provider.unpaidHutangTotal)}',
                              style: TextStyle(
                                fontSize: 11,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                ),
              ),
            ),

          Text(
            'Transaksi Tanggal Ini (${transactions.length})',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),

          if (transactions.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Theme.of(context).cardTheme.color,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: palette.cardBorder),
              ),
              child: const Column(
                children: [
                  Icon(Icons.receipt_long_outlined,
                      size: 40, color: Colors.grey),
                  SizedBox(height: 8),
                  Text(
                    'Belum ada transaksi pada tanggal ini.',
                    style: TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            )
          else
            ...transactions.map(
              (tx) => TransactionTile(
                transaction: tx,
                onEdit: () => CommandInputSheet.show(
                  context,
                  existingTransaction: tx,
                ),
                onDelete: () => _confirmDelete(context, provider, tx),
              ),
            ),
        ],
      ),
    );
  }
}

class _MetricBox extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color iconColor;

  const _MetricBox({
    required this.label,
    required this.value,
    required this.icon,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(icon, color: iconColor, size: 18),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
