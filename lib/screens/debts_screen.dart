import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/debt_record.dart';
import '../providers/cash_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class DebtsScreen extends StatelessWidget {
  const DebtsScreen({super.key});

  Future<void> _showAddDebtDialog(BuildContext context) async {
    final nameController = TextEditingController();
    final amountController = TextEditingController();
    final descController = TextEditingController();
    var debtType = DebtType.piutang;
    var recordTx = true;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Tambah Hutang / Piutang'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<DebtType>(
                  segments: const [
                    ButtonSegment(
                      value: DebtType.piutang,
                      label: Text('Piutang'),
                    ),
                    ButtonSegment(
                      value: DebtType.hutang,
                      label: Text('Hutang'),
                    ),
                  ],
                  selected: {debtType},
                  onSelectionChanged: (s) =>
                      setState(() => debtType = s.first),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nama Orang',
                    hintText: 'Contoh: Budi',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: amountController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Nominal (Rp)',
                    prefixText: 'Rp ',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descController,
                  decoration: const InputDecoration(
                    labelText: 'Keterangan (opsional)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 6),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: recordTx,
                  onChanged: (v) => setState(() => recordTx = v ?? true),
                  title: Text(
                    debtType == DebtType.hutang
                        ? 'Catat sebagai Pemasukan sekarang'
                        : 'Catat sebagai Pengeluaran sekarang',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && context.mounted) {
      final amount =
          int.tryParse(amountController.text.replaceAll(RegExp(r'[^0-9]'), ''));
      if (amount == null || amount <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nominal harus lebih dari 0.')),
        );
      } else {
        final person = nameController.text.trim().isEmpty
            ? 'Teman'
            : nameController.text.trim();
        await context.read<CashProvider>().addDebt(
              DebtRecord(
                debtType: debtType,
                personName: person,
                amount: amount,
                description: descController.text.trim(),
                createdAt: DateTime.now(),
              ),
              recordTransaction: recordTx,
            );
      }
    }

    nameController.dispose();
    amountController.dispose();
    descController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CashProvider>();
    final palette = AppThemes.paletteOf(context);

    final piutangList =
        provider.debts.where((d) => d.debtType == DebtType.piutang).toList();
    final hutangList =
        provider.debts.where((d) => d.debtType == DebtType.hutang).toList();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'Hutang & Piutang',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Piutang (Teman)'),
              Tab(text: 'Hutang Saya'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _showAddDebtDialog(context),
          icon: const Icon(Icons.add),
          label: const Text('Tambah'),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: Row(
                children: [
                  Expanded(
                    child: _SummaryMiniCard(
                      label: 'Total Piutang Aktif',
                      value: AppFormatters.formatRupiah(
                        provider.unpaidPiutangTotal,
                      ),
                      color: palette.incomeColor,
                      borderColor: palette.cardBorder,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SummaryMiniCard(
                      label: 'Total Hutang Aktif',
                      value: AppFormatters.formatRupiah(
                        provider.unpaidHutangTotal,
                      ),
                      color: palette.expenseColor,
                      borderColor: palette.cardBorder,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _DebtList(
                    items: piutangList,
                    emptyText:
                        'Belum ada catatan piutang.\nContoh suara: "temen saya pinjam uang 200 ribu"',
                  ),
                  _DebtList(
                    items: hutangList,
                    emptyText:
                        'Belum ada catatan hutang.\nContoh suara: "saya pinjem temen saya 250 ribu"',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryMiniCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final Color borderColor;

  const _SummaryMiniCard({
    required this.label,
    required this.value,
    required this.color,
    required this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: color,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _DebtList extends StatelessWidget {
  final List<DebtRecord> items;
  final String emptyText;

  const _DebtList({required this.items, required this.emptyText});

  Future<void> _confirmPay(
    BuildContext context,
    CashProvider provider,
    DebtRecord debt,
  ) async {
    var recordTx = true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Tandai Lunas?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${debt.debtType.label}: ${debt.personName} (${AppFormatters.formatRupiah(debt.amount)})',
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: recordTx,
                onChanged: (v) => setState(() => recordTx = v ?? true),
                title: Text(
                  debt.debtType == DebtType.hutang
                      ? 'Catat sebagai Pengeluaran kas'
                      : 'Catat sebagai Pemasukan kas',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Ya, Lunas'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      await provider.markDebtPaid(
        debt,
        createSettlementTransaction: recordTx,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppThemes.paletteOf(context);
    final provider = context.read<CashProvider>();

    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            emptyText,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final debt = items[index];
        final isPiutang = debt.debtType == DebtType.piutang;
        final accent = isPiutang ? palette.incomeColor : palette.expenseColor;

        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: palette.cardBorder),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        debt.personName,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: debt.isPaid
                            ? palette.incomeBg
                            : palette.expenseBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        debt.isPaid ? 'Lunas' : 'Belum Lunas',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: debt.isPaid
                              ? palette.incomeColor
                              : palette.expenseColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  AppFormatters.formatRupiah(debt.amount),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: accent,
                  ),
                ),
                if (debt.description.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    debt.description,
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        debt.isPaid && debt.paidAt != null
                            ? 'Lunas: ${AppFormatters.formatDateOnly(debt.paidAt!)}'
                            : 'Dicatat: ${AppFormatters.formatDateOnly(debt.createdAt)}',
                        style: TextStyle(
                          fontSize: 11,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (!debt.isPaid)
                      TextButton.icon(
                        onPressed: () => _confirmPay(context, provider, debt),
                        icon: const Icon(Icons.check_circle_outline, size: 16),
                        label: const Text('Tandai Lunas'),
                      ),
                    IconButton(
                      onPressed: debt.id == null
                          ? null
                          : () => provider.deleteDebt(debt.id!),
                      icon: const Icon(
                        Icons.delete_outline,
                        size: 18,
                        color: Colors.red,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
