import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/cash_category.dart';
import '../models/cash_transaction.dart';
import '../models/debt_record.dart';
import '../providers/cash_provider.dart';
import '../services/indonesian_cash_parser.dart';
import '../services/voice_service.dart';
import '../utils/formatters.dart';

class CommandInputSheet extends StatefulWidget {
  final bool startWithVoice;
  final CashTransaction? existingTransaction;
  final String? initialCommandText;

  const CommandInputSheet({
    super.key,
    this.startWithVoice = false,
    this.existingTransaction,
    this.initialCommandText,
  });

  static Future<void> show(
    BuildContext context, {
    bool startWithVoice = false,
    CashTransaction? existingTransaction,
    String? initialCommandText,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => CommandInputSheet(
        startWithVoice: startWithVoice,
        existingTransaction: existingTransaction,
        initialCommandText: initialCommandText,
      ),
    );
  }

  @override
  State<CommandInputSheet> createState() => _CommandInputSheetState();
}

class _CommandInputSheetState extends State<CommandInputSheet> {
  final TextEditingController _commandController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  final FocusNode _commandFocusNode = FocusNode();

  CommandIntent _intent = CommandIntent.transaction;
  TransactionType _txType = TransactionType.expense;
  CashCategory _category = CashCategory.lainnya;
  DebtType? _detectedDebtType;
  String? _detectedPersonName;
  DateTime _selectedDateTime = DateTime.now();
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingTransaction;
    if (existing != null) {
      _txType = existing.type;
      _category = existing.category;
      _amountController.text = existing.amount.toString();
      _descController.text = existing.description;
      _selectedDateTime = existing.transactionAt;
      _commandController.text = existing.rawInput ?? '';
    } else if (widget.initialCommandText != null) {
      _commandController.text = widget.initialCommandText!;
      _applyParsedCommand(widget.initialCommandText!);
    }

    if (widget.startWithVoice && existing == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _toggleVoice();
      });
    } else if (existing == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          final voice = context.read<VoiceService>();
          if (voice.voiceSupport == null) {
            voice.checkIndonesianVoiceSupport();
          }
        }
      });
    }
  }

  @override
  void dispose() {
    _commandController.dispose();
    _amountController.dispose();
    _descController.dispose();
    _commandFocusNode.dispose();
    super.dispose();
  }

  void _applyParsedCommand(String text) {
    if (text.trim().isEmpty) return;
    final parsed = IndonesianCashParser.parse(text);
    setState(() {
      _intent = parsed.intent;
      if (parsed.type != null) {
        _txType = parsed.type!;
      }
      if (parsed.amount != null) {
        _amountController.text = parsed.amount.toString();
      }
      _selectedDateTime = parsed.transactionAt;
      _descController.text = parsed.description;
      _category = parsed.category;
      _detectedDebtType = parsed.detectedDebtType;
      _detectedPersonName = parsed.detectedPersonName;
    });
  }

  Future<void> _toggleVoice() async {
    final voice = context.read<VoiceService>();
    if (voice.isListening) {
      await voice.stopListening();
      return;
    }

    await voice.startListening(
      onResult: (text) {
        _commandController.text = text;
        _applyParsedCommand(text);
      },
    );
  }

  void _switchToTypingMode() {
    final voice = context.read<VoiceService>();
    voice.stopListening();
    voice.resetState();
    FocusScope.of(context).requestFocus(_commandFocusNode);
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _selectedDateTime,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selectedDateTime),
    );
    if (time == null || !mounted) return;

    setState(() {
      _selectedDateTime = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _save() async {
    final cleanAmount =
        int.tryParse(_amountController.text.replaceAll(RegExp(r'[^0-9]'), ''));
    if (cleanAmount == null || cleanAmount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Masukkan nominal yang valid (> 0).')),
      );
      return;
    }

    setState(() => _isSaving = true);
    final cashProvider = context.read<CashProvider>();

    try {
      if (_intent == CommandIntent.setOpeningBalance) {
        await cashProvider.setOpeningBalance(_selectedDateTime, cleanAmount);
        if (mounted) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Saldo awal ${AppFormatters.formatDateOnly(_selectedDateTime)} diubah menjadi ${AppFormatters.formatRupiah(cleanAmount)}',
              ),
            ),
          );
        }
      } else {
        final desc = _descController.text.trim().isEmpty
            ? _txType.label
            : _descController.text.trim();
        final raw = _commandController.text.trim().isEmpty
            ? null
            : _commandController.text.trim();

        if (widget.existingTransaction != null) {
          final updated = widget.existingTransaction!.copyWith(
            type: _txType,
            amount: cleanAmount,
            description: desc,
            category: _category,
            transactionAt: _selectedDateTime,
            rawInput: raw,
          );
          await cashProvider.updateTransaction(updated);
        } else {
          await cashProvider.addTransaction(
            CashTransaction(
              type: _txType,
              amount: cleanAmount,
              description: desc,
              category: _category,
              transactionAt: _selectedDateTime,
              rawInput: raw,
            ),
            debtType: _detectedDebtType,
            debtPersonName: _detectedPersonName,
          );
        }

        if (mounted) {
          String message = 'Transaksi berhasil disimpan.';
          if (_txType == TransactionType.expense) {
            final budget = cashProvider.getBudgetForCategory(_category);
            if (budget != null && budget.isOverLimit) {
              message =
                  'Tersimpan! ⚠️ Anggaran ${_category.label} sudah melewati batas (${budget.percentage}%).';
            } else if (budget != null && budget.isWarning) {
              message =
                  'Tersimpan! ⚠️ Anggaran ${_category.label} mendekati batas (${budget.percentage}%).';
            }
          }
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(message)),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final voice = context.watch<VoiceService>();
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isEdit = widget.existingTransaction != null;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    isEdit ? 'Edit Transaksi' : 'Catat Kas (Suara / Ketik)',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
                IconButton(
                  onPressed: () {
                    voice.stopListening();
                    Navigator.of(context).pop();
                  },
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Voice + Text Command Input Row
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _commandController,
                    focusNode: _commandFocusNode,
                    maxLines: 2,
                    minLines: 1,
                    decoration: InputDecoration(
                      hintText:
                          'Contoh: "saya beli bakso 2 ribu" atau "ganti saldo awal 67 juta 300 ribu"',
                      hintStyle: const TextStyle(fontSize: 13),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      prefixIcon: const Icon(Icons.chat_bubble_outline),
                      suffixIcon: _commandController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _commandController.clear();
                                setState(() {});
                              },
                            )
                          : null,
                    ),
                    onChanged: _applyParsedCommand,
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 54,
                  width: 54,
                  child: FilledButton(
                    onPressed: _toggleVoice,
                    style: FilledButton.styleFrom(
                      padding: EdgeInsets.zero,
                      backgroundColor: voice.isListening
                          ? Colors.red.shade600
                          : Theme.of(context).colorScheme.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Icon(
                      voice.isListening ? Icons.stop_rounded : Icons.mic_rounded,
                      size: 28,
                    ),
                  ),
                ),
              ],
            ),

            if (voice.isListening)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Mendengarkan (${voice.selectedLocaleId})... silakan bicara.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),

            // Offline / missing id_ID prompt with explicit user choices
            if (voice.status == VoiceStatus.offlineLanguageMissing ||
                (voice.voiceSupport != null &&
                    voice.voiceSupport!.needsDownload))
              _OfflineLanguageChoiceCard(
                message: voice.status == VoiceStatus.offlineLanguageMissing
                    ? voice.errorMessage
                    : voice.voiceSupport!.message,
                onDownloadIndonesian: () async {
                  final triggered = await voice.downloadIndonesianVoiceModel();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      duration: const Duration(seconds: 6),
                      content: Text(
                        triggered
                            ? 'Permintaan unduhan Bahasa Indonesia (id-ID) dikirim ke sistem Android.'
                            : 'Pilih Google / Speech Services -> Pengenalan ucapan offline -> Unduh Bahasa Indonesia.',
                      ),
                    ),
                  );
                },
                onUseTypingMode: _switchToTypingMode,
              )
            else if (voice.status == VoiceStatus.permissionDenied ||
                voice.status == VoiceStatus.unavailable ||
                voice.status == VoiceStatus.error)
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.orange.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: Colors.orange.shade800),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        voice.errorMessage,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.orange.shade900,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _switchToTypingMode,
                      child: const Text('Ketik Saja'),
                    ),
                  ],
                ),
              ),

            const Divider(height: 24),

            // Intent selector (Transaksi vs Saldo Awal)
            SegmentedButton<CommandIntent>(
              segments: const [
                ButtonSegment(
                  value: CommandIntent.transaction,
                  label: Text('Transaksi'),
                  icon: Icon(Icons.receipt_long),
                ),
                ButtonSegment(
                  value: CommandIntent.setOpeningBalance,
                  label: Text('Saldo Awal'),
                  icon: Icon(Icons.account_balance_wallet),
                ),
              ],
              selected: {_intent},
              onSelectionChanged: (val) {
                setState(() => _intent = val.first);
              },
            ),
            const SizedBox(height: 12),

            if (_intent == CommandIntent.transaction) ...[
              SegmentedButton<TransactionType>(
                segments: const [
                  ButtonSegment(
                    value: TransactionType.expense,
                    label: Text('Pengeluaran'),
                    icon: Icon(Icons.arrow_upward),
                  ),
                  ButtonSegment(
                    value: TransactionType.income,
                    label: Text('Pemasukan'),
                    icon: Icon(Icons.arrow_downward),
                  ),
                ],
                selected: {_txType},
                onSelectionChanged: (val) {
                  setState(() => _txType = val.first);
                },
              ),
              const SizedBox(height: 12),
            ],

            TextField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: _intent == CommandIntent.setOpeningBalance
                    ? 'Saldo Awal (Rp)'
                    : 'Jumlah (Rp)',
                prefixText: 'Rp ',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 12),

            InkWell(
              onTap: _pickDateTime,
              borderRadius: BorderRadius.circular(12),
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Waktu',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  prefixIcon: const Icon(Icons.calendar_today),
                ),
                child: Text(AppFormatters.formatDateTime(_selectedDateTime)),
              ),
            ),

            if (_intent == CommandIntent.transaction) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<CashCategory>(
                value: _category,
                decoration: InputDecoration(
                  labelText: 'Kategori',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  prefixIcon: const Icon(Icons.label_outline),
                ),
                items: CashCategory.values
                    .map(
                      (c) => DropdownMenuItem(
                        value: c,
                        child: Text(c.label),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _category = val);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _descController,
                decoration: InputDecoration(
                  labelText: 'Keterangan',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  prefixIcon: const Icon(Icons.notes),
                ),
              ),
              if (_detectedDebtType != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      const Icon(Icons.swap_horiz_rounded, size: 16),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Otomatis dicatat ke ${_detectedDebtType!.label} (${_detectedPersonName ?? "Teman"}).',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
            ],

            const SizedBox(height: 16),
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
                  : const Icon(Icons.check),
              label: Text(
                _intent == CommandIntent.setOpeningBalance
                    ? 'Simpan Saldo Awal'
                    : 'Simpan Transaksi',
              ),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OfflineLanguageChoiceCard extends StatelessWidget {
  final String message;
  final VoidCallback onDownloadIndonesian;
  final VoidCallback onUseTypingMode;

  const _OfflineLanguageChoiceCard({
    required this.message,
    required this.onDownloadIndonesian,
    required this.onUseTypingMode,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.amber.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.wifi_off_rounded, color: Colors.amber.shade900),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Mode Offline / Paket Bahasa id_ID',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.amber.shade900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            message,
            style: TextStyle(fontSize: 12, color: Colors.amber.shade900),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onDownloadIndonesian,
                  icon: const Icon(Icons.download_rounded, size: 18),
                  label: const Text('Unduh id_ID'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: onUseTypingMode,
                  icon: const Icon(Icons.keyboard_rounded, size: 18),
                  label: const Text('Mode Ketik'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
