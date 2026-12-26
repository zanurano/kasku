import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/budget_item.dart';
import '../models/cash_category.dart';
import '../providers/cash_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class BudgetsScreen extends StatelessWidget {
  const BudgetsScreen({super.key});

  static const List<CashCategory> _expenseCategories = [
    CashCategory.makanMinum,
    CashCategory.belanja,
    CashCategory.transportasi,
    CashCategory.tagihan,
    CashCategory.hutangPiutang,
    CashCategory.lainnya,
  ];

  Future<void> _showSetBudgetDialog(
    BuildContext context, {
    CashCategory? initialCategory,
    int? initialLimit,
  }) async {
    var selectedCategory = initialCategory ?? CashCategory.makanMinum;
    final limitController = TextEditingController(
      text: initialLimit != null ? initialLimit.toString() : '',
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Atur Anggaran Bulanan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<CashCategory>(
                value: selectedCategory,
                decoration: const InputDecoration(
                  labelText: 'Kategori Pengeluaran',
                  border: OutlineInputBorder(),
                ),
                items: _expenseCategories
                    .map(
                      (c) => DropdownMenuItem(value: c, child: Text(c.label)),
                    )
                    .toList(),
                onChanged: initialCategory != null
                    ? null
                    : (val) {
                        if (val != null) {
                          setState(() => selectedCategory = val);
                        }
                      },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: limitController,
                keyboardType: TextInputType.number,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Batas Bulanan (Rp)',
                  hintText: 'Contoh: 1500000',
                  prefixText: 'Rp ',
                  border: OutlineInputBorder(),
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
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && context.mounted) {
      final limit =
          int.tryParse(limitController.text.replaceAll(RegExp(r'[^0-9]'), ''));
      if (limit == null || limit <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Batas anggaran harus lebih dari 0.')),
        );
      } else {
        await context.read<CashProvider>().setBudget(selectedCategory, limit);
      }
    }
    limitController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CashProvider>();
    final palette = AppThemes.paletteOf(context);
    final budgets = provider.budgets;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Anggaran Bulanan',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showSetBudgetDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('Atur Anggaran'),
      ),
      body: budgets.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.pie_chart_outline_rounded,
                      size: 52,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Belum ada anggaran bulanan.',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Atur batas pengeluaran per kategori agar Kasku memberi peringatan dini saat mencapai 80% atau melewati batas.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              itemCount: budgets.length,
              itemBuilder: (context, index) {
                final item = budgets[index];
                return _BudgetCard(
                  item: item,
                  borderColor: palette.cardBorder,
                  onEdit: () => _showSetBudgetDialog(
                    context,
                    initialCategory: item.category,
                    initialLimit: item.monthlyLimit,
                  ),
                  onDelete: () => provider.deleteBudget(item.category),
                );
              },
            ),
    );
  }
}

class _BudgetCard extends StatelessWidget {
  final BudgetItem item;
  final Color borderColor;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _BudgetCard({
    required this.item,
    required this.borderColor,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppThemes.paletteOf(context);
    final Color barColor;
    final String statusText;

    if (item.isOverLimit) {
      barColor = palette.expenseColor;
      statusText = 'Melewati Batas!';
    } else if (item.isWarning) {
      barColor = Colors.orange.shade700;
      statusText = 'Mendekati Batas';
    } else {
      barColor = palette.incomeColor;
      statusText = 'Aman';
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.category.label,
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
                    color: barColor.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$statusText (${item.percentage}%)',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: barColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: item.ratio.clamp(0.0, 1.0),
                minHeight: 8,
                backgroundColor: barColor.withOpacity(0.14),
                valueColor: AlwaysStoppedAnimation<Color>(barColor),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Terpakai: ${AppFormatters.formatRupiah(item.spentThisMonth)} / ${AppFormatters.formatRupiah(item.monthlyLimit)}',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                IconButton(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  tooltip: 'Ubah',
                ),
                IconButton(
                  onPressed: onDelete,
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: Colors.red,
                  ),
                  tooltip: 'Hapus',
                ),
              ],
            ),
            Text(
              item.remaining >= 0
                  ? 'Sisa anggaran: ${AppFormatters.formatRupiah(item.remaining)}'
                  : 'Melebihi: ${AppFormatters.formatRupiah(item.remaining.abs())}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: barColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
