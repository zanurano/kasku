import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/cash_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class InitialBalanceSheet extends StatefulWidget {
  const InitialBalanceSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const InitialBalanceSheet(),
    );
  }

  @override
  State<InitialBalanceSheet> createState() => _InitialBalanceSheetState();
}

class _InitialBalanceSheetState extends State<InitialBalanceSheet> {
  final TextEditingController _amountController = TextEditingController();
  bool _isSaving = false;

  static const List<int> _presets = [0, 100000, 500000, 1000000];

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  int _parseAmount() {
    final digits = _amountController.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return 0;
    return int.tryParse(digits) ?? 0;
  }

  Future<void> _save() async {
    final amount = _parseAmount();
    setState(() => _isSaving = true);
    try {
      await context.read<CashProvider>().completeInitialBalanceSetup(amount);
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Saldo awal diatur ke ${AppFormatters.formatRupiah(amount)}.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _skip() async {
    setState(() => _isSaving = true);
    try {
      await context.read<CashProvider>().skipInitialBalanceSetup();
      if (mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppThemes.paletteOf(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final parsedAmount = _parseAmount();

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                const CircleAvatar(
                  radius: 24,
                  backgroundColor: Color(0xFFCCFBF1),
                  child: Icon(
                    Icons.account_balance_wallet_rounded,
                    color: Color(0xFF0F766E),
                    size: 28,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Selamat Datang di Kasku!',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const Text(
                        'Masukkan Saldo Awal Anda',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: palette.infoBoxBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: palette.infoBoxBorder),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    color: palette.infoBoxText,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Saldo awal adalah jumlah uang tunai atau saldo yang Anda pegang saat ini sebelum mulai mencatat transaksi. Dengan mengaturnya sekarang, perhitungan saldo akhir dan selisih harian akan langsung akurat.',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: palette.infoBoxText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              autofocus: false,
              decoration: InputDecoration(
                labelText: 'Saldo Awal (Rp)',
                hintText: 'Contoh: 500000',
                prefixText: 'Rp ',
                helperText: parsedAmount > 0
                    ? 'Terbaca: ${AppFormatters.formatRupiah(parsedAmount)}'
                    : 'Kosongkan atau isi 0 jika ingin mulai dari Rp 0.',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: _presets.map((val) {
                return ActionChip(
                  label: Text(AppFormatters.formatRupiah(val)),
                  onPressed: () {
                    setState(() {
                      _amountController.text = val == 0 ? '' : val.toString();
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _isSaving ? null : _save,
              icon: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_rounded),
              label: const Text('Simpan Saldo Awal'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _isSaving ? null : _skip,
              child: const Text('Lewati (Mulai dari Rp 0)'),
            ),
            const SizedBox(height: 4),
            Text(
              'Saldo awal tetap bisa diubah kapan saja lewat tombol "Ubah" atau perintah suara di Beranda.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }
}
