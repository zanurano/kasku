import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/cash_category.dart';
import '../models/cash_transaction.dart';
import '../providers/cash_provider.dart';
import '../utils/formatters.dart';
import '../widgets/command_input_sheet.dart';
import '../widgets/transaction_tile.dart';

enum _DateFilterPreset { all, today, week, month, custom }

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  TransactionType? _filterType;
  CashCategory? _filterCategory;
  _DateFilterPreset _datePreset = _DateFilterPreset.all;
  DateTimeRange? _customRange;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  (DateTime?, DateTime?) _resolveDateRange() {
    final now = DateTime.now();
    switch (_datePreset) {
      case _DateFilterPreset.all:
        return (null, null);
      case _DateFilterPreset.today:
        return (
          DateTime(now.year, now.month, now.day),
          DateTime(now.year, now.month, now.day, 23, 59, 59, 999),
        );
      case _DateFilterPreset.week:
        final start = DateTime(now.year, now.month, now.day)
            .subtract(const Duration(days: 6));
        return (
          start,
          DateTime(now.year, now.month, now.day, 23, 59, 59, 999),
        );
      case _DateFilterPreset.month:
        return (
          DateTime(now.year, now.month, 1),
          DateTime(now.year, now.month, now.day, 23, 59, 59, 999),
        );
      case _DateFilterPreset.custom:
        if (_customRange == null) return (null, null);
        return (
          DateTime(
            _customRange!.start.year,
            _customRange!.start.month,
            _customRange!.start.day,
          ),
          DateTime(
            _customRange!.end.year,
            _customRange!.end.month,
            _customRange!.end.day,
            23,
            59,
            59,
            999,
          ),
        );
    }
  }

  void _applyFilter() {
    final (start, end) = _resolveDateRange();
    context.read<CashProvider>().loadHistory(
          start: start,
          end: end,
          type: _filterType,
          category: _filterCategory,
          query: _searchController.text,
        );
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDateRange: _customRange ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 7)),
            end: now,
          ),
    );
    if (picked != null) {
      setState(() {
        _datePreset = _DateFilterPreset.custom;
        _customRange = picked;
      });
      _applyFilter();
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
    final provider = context.watch<CashProvider>();
    final items = provider.allTransactions;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'Cari keterangan transaksi...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        _applyFilter();
                      },
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              isDense: true,
            ),
            onChanged: (_) => _applyFilter(),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              FilterChip(
                label: const Text('Semua'),
                selected: _filterType == null,
                onSelected: (_) {
                  setState(() => _filterType = null);
                  _applyFilter();
                },
              ),
              const SizedBox(width: 6),
              FilterChip(
                label: const Text('Pemasukan'),
                selected: _filterType == TransactionType.income,
                onSelected: (_) {
                  setState(() => _filterType = TransactionType.income);
                  _applyFilter();
                },
              ),
              const SizedBox(width: 6),
              FilterChip(
                label: const Text('Pengeluaran'),
                selected: _filterType == TransactionType.expense,
                onSelected: (_) {
                  setState(() => _filterType = TransactionType.expense);
                  _applyFilter();
                },
              ),
              const SizedBox(width: 10),
              ActionChip(
                avatar: const Icon(Icons.date_range_rounded, size: 16),
                label: Text(
                  _datePreset == _DateFilterPreset.custom && _customRange != null
                      ? '${AppFormatters.formatDateOnly(_customRange!.start)} - ${AppFormatters.formatDateOnly(_customRange!.end)}'
                      : _datePreset == _DateFilterPreset.today
                          ? 'Hari Ini'
                          : _datePreset == _DateFilterPreset.week
                              ? '7 Hari'
                              : _datePreset == _DateFilterPreset.month
                                  ? 'Bulan Ini'
                                  : 'Pilih Tanggal',
                ),
                onPressed: _pickCustomRange,
              ),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('Semua Waktu'),
                selected: _datePreset == _DateFilterPreset.all,
                onSelected: (_) {
                  setState(() => _datePreset = _DateFilterPreset.all);
                  _applyFilter();
                },
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('Hari Ini'),
                selected: _datePreset == _DateFilterPreset.today,
                onSelected: (_) {
                  setState(() => _datePreset = _DateFilterPreset.today);
                  _applyFilter();
                },
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('7 Hari'),
                selected: _datePreset == _DateFilterPreset.week,
                onSelected: (_) {
                  setState(() => _datePreset = _DateFilterPreset.week);
                  _applyFilter();
                },
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('Bulan Ini'),
                selected: _datePreset == _DateFilterPreset.month,
                onSelected: (_) {
                  setState(() => _datePreset = _DateFilterPreset.month);
                  _applyFilter();
                },
              ),
              const SizedBox(width: 8),
              PopupMenuButton<CashCategory?>(
                onSelected: (cat) {
                  setState(() => _filterCategory = cat);
                  _applyFilter();
                },
                itemBuilder: (_) => [
                  const PopupMenuItem<CashCategory?>(
                    value: null,
                    child: Text('Semua Kategori'),
                  ),
                  ...CashCategory.values.map(
                    (c) => PopupMenuItem<CashCategory?>(
                      value: c,
                      child: Text(c.label),
                    ),
                  ),
                ],
                child: Chip(
                  avatar: const Icon(Icons.label_outline, size: 16),
                  label: Text(_filterCategory?.label ?? 'Kategori'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: items.isEmpty
              ? Center(
                  child: Text(
                    'Tidak ada riwayat transaksi.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final tx = items[index];
                    return TransactionTile(
                      transaction: tx,
                      showFullDate: true,
                      onEdit: () => CommandInputSheet.show(
                        context,
                        existingTransaction: tx,
                      ),
                      onDelete: () => _confirmDelete(context, provider, tx),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
