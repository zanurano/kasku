import '../models/cash_category.dart';
import '../models/cash_transaction.dart';
import '../models/debt_record.dart';

enum CommandIntent {
  transaction,
  setOpeningBalance,
}

class ParsedCashCommand {
  final CommandIntent intent;
  final TransactionType? type;
  final int? amount;
  final DateTime transactionAt;
  final String description;
  final CashCategory category;
  final DebtType? detectedDebtType;
  final String? detectedPersonName;
  final String rawText;

  const ParsedCashCommand({
    required this.intent,
    this.type,
    this.amount,
    required this.transactionAt,
    required this.description,
    this.category = CashCategory.lainnya,
    this.detectedDebtType,
    this.detectedPersonName,
    required this.rawText,
  });

  bool get isValid => amount != null && amount! > 0;
}

class IndonesianCashParser {
  static const Map<String, int> _wordNumbers = {
    'nol': 0,
    'satu': 1,
    'dua': 2,
    'tiga': 3,
    'empat': 4,
    'lima': 5,
    'enam': 6,
    'tujuh': 7,
    'delapan': 8,
    'sembilan': 9,
    'sepuluh': 10,
    'sebelas': 11,
  };

  static const Map<String, int> _multipliers = {
    'miliar': 1000000000,
    'milyar': 1000000000,
    'juta': 1000000,
    'jt': 1000000,
    'ribu': 1000,
    'rb': 1000,
    'ratus': 100,
  };

  static ParsedCashCommand parse(String input, {DateTime? now}) {
    final referenceNow = now ?? DateTime.now();
    final rawText = input.trim();
    var working = rawText.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

    // 1. Extract date and time first so time digits (e.g. "jam 3 sore")
    //    are not misread as money amounts.
    final dtResult = _extractDateTime(working, referenceNow);
    final parsedDateTime = dtResult.dateTime;
    working = dtResult.remainingText;

    // 2. Detect intent (opening balance change vs regular transaction)
    final isSetOpening = RegExp(
      r'\b(ganti|ubah|set|atur|perbarui|update)\s+saldo\s+awal\b',
    ).hasMatch(working) ||
        RegExp(r'^saldo\s+awal\b').hasMatch(working);

    // 3. Normalize spoken number words & extract amount
    final normalizedForAmount = _normalizeSpokenNumbers(working);
    final amountResult = _extractAmount(normalizedForAmount);
    final amount = amountResult.amount;

    if (isSetOpening) {
      return ParsedCashCommand(
        intent: CommandIntent.setOpeningBalance,
        amount: amount,
        transactionAt: parsedDateTime,
        description: 'Ubah saldo awal harian',
        rawText: rawText,
      );
    }

    // 4. Classify income vs expense using context-aware rules
    final txType = _classifyType(working);

    // 5. Build clean description
    final description = _cleanDescription(amountResult.remainingText, txType);

    // 6. Auto-detect category & borrowing/lending record
    final category = detectCategory(working, txType);
    final debtInfo = _detectDebtInfo(working);

    return ParsedCashCommand(
      intent: CommandIntent.transaction,
      type: txType,
      amount: amount,
      transactionAt: parsedDateTime,
      description: description,
      category: category,
      detectedDebtType: debtInfo?.$1,
      detectedPersonName: debtInfo?.$2,
      rawText: rawText,
    );
  }

  static CashCategory detectCategory(String text, TransactionType type) {
    final lower = text.toLowerCase();

    if (RegExp(
      r'\b(pinjam|pinjem|minjam|minjem|ngutang|hutang|utang|piutang|cicilan|cicil|nyicil)\b',
    ).hasMatch(lower)) {
      return CashCategory.hutangPiutang;
    }

    if (type == TransactionType.income) {
      if (RegExp(r'\b(gajian|gaji|upah|honor|tunjangan|thr)\b').hasMatch(lower)) {
        return CashCategory.gaji;
      }
      return CashCategory.pendapatanLain;
    }

    if (RegExp(
      r'\b(makan|minum|bakso|mie|nasi|kopi|teh|warung|resto|restoran|cafe|kafe|jajan|snack|roti|ayam|sate|soto|kantin)\b',
    ).hasMatch(lower)) {
      return CashCategory.makanMinum;
    }
    if (RegExp(
      r'\b(bensin|bbm|pertalite|pertamax|solar|ojol|gojek|grab|maxim|parkir|tol|servis|service|oli|ban|kereta|bus|tiket|pesawat|ongkir|transport)\b',
    ).hasMatch(lower)) {
      return CashCategory.transportasi;
    }
    if (RegExp(
      r'\b(listrik|pln|pdam|air|internet|wifi|indihome|pulsa|kuota|paket data|bpjs|pajak|sewa|kontrakan|kos|tagihan|langganan|netflix|spotify)\b',
    ).hasMatch(lower)) {
      return CashCategory.tagihan;
    }
    if (RegExp(
      r'\b(belanja|supermarket|minimarket|indomaret|alfamart|pasar|toko|mall|shopee|tokopedia|lazada|beli|baju|sepatu|sabun|beras|sembako)\b',
    ).hasMatch(lower)) {
      return CashCategory.belanja;
    }

    return CashCategory.lainnya;
  }

  static (DebtType, String)? _detectDebtInfo(String text) {
    // Someone else borrows from me -> PIUTANG (they owe me)
    final piutangMatch = RegExp(
      r'\b(teman|temen|adik|kakak|saudara|keluarga|tetangga|rekan|kawan|dia)\s+(?:saya\s+|aku\s+)?(?:pinjam|pinjem|minjam|minjem|ngutang|hutang)\b',
    ).firstMatch(text);
    if (piutangMatch != null) {
      return (DebtType.piutang, _capitalize(piutangMatch.group(1)!));
    }

    // I borrow from someone -> HUTANG (I owe them)
    final hutangMatch = RegExp(
      r'\b(?:saya|aku|gue|gw)\s+(?:pinjam|pinjem|minjam|minjem|ngutang)\s+(?:ke\s+|sama\s+|dari\s+)?([a-z]+)?',
    ).firstMatch(text);
    if (hutangMatch != null) {
      final target = hutangMatch.group(1);
      final validTarget = (target != null &&
              target.isNotEmpty &&
              !const {'uang', 'duit', 'dana'}.contains(target))
          ? _capitalize(target)
          : 'Teman';
      return (DebtType.hutang, validTarget);
    }

    return null;
  }

  static String _capitalize(String s) {
    if (s.isEmpty) return s;
    return '${s[0].toUpperCase()}${s.substring(1)}';
  }

  static _DateTimeExtraction _extractDateTime(String text, DateTime now) {
    var remaining = text;
    var targetDate = DateTime(now.year, now.month, now.day);
    var hour = now.hour;
    var minute = now.minute;

    // Relative date detection
    if (RegExp(r'\bkemarin\s+lusa\b').hasMatch(remaining)) {
      targetDate = targetDate.subtract(const Duration(days: 2));
      remaining = remaining.replaceAll(RegExp(r'\bkemarin\s+lusa\b'), ' ');
    } else if (RegExp(r'\bkemarin\b').hasMatch(remaining)) {
      targetDate = targetDate.subtract(const Duration(days: 1));
      remaining = remaining.replaceAll(RegExp(r'\bkemarin\b'), ' ');
    } else if (RegExp(r'\blusa\b').hasMatch(remaining)) {
      targetDate = targetDate.add(const Duration(days: 2));
      remaining = remaining.replaceAll(RegExp(r'\blusa\b'), ' ');
    } else if (RegExp(r'\bbesok\b').hasMatch(remaining)) {
      targetDate = targetDate.add(const Duration(days: 1));
      remaining = remaining.replaceAll(RegExp(r'\bbesok\b'), ' ');
    } else if (RegExp(r'\bhari\s+ini\b').hasMatch(remaining)) {
      remaining = remaining.replaceAll(RegExp(r'\bhari\s+ini\b'), ' ');
    }

    // Explicit time detection: "jam 3 sore", "pukul 14.30", "jam 8 malam"
    final timeRegex = RegExp(
      r'\b(?:jam|pukul)\s+(\d{1,2})(?:[:.](\d{1,2}))?(?:\s*(pagi|siang|sore|malam|malem))?\b',
    );
    final timeMatch = timeRegex.firstMatch(remaining);
    if (timeMatch != null) {
      var parsedHour = int.tryParse(timeMatch.group(1)!) ?? hour;
      final parsedMinute =
          timeMatch.group(2) != null ? (int.tryParse(timeMatch.group(2)!) ?? 0) : 0;
      final period = timeMatch.group(3);

      if (period == 'sore') {
        if (parsedHour < 12) parsedHour += 12;
      } else if (period == 'siang') {
        if (parsedHour >= 1 && parsedHour <= 5) parsedHour += 12;
      } else if (period == 'malam' || period == 'malem') {
        if (parsedHour == 12) {
          parsedHour = 0;
        } else if (parsedHour >= 1 && parsedHour <= 11) {
          parsedHour += 12;
        }
      } else if (period == 'pagi') {
        if (parsedHour == 12) parsedHour = 0;
      }

      hour = parsedHour.clamp(0, 23);
      minute = parsedMinute.clamp(0, 59);
      remaining = remaining.replaceRange(timeMatch.start, timeMatch.end, ' ');
    }

    remaining = remaining.replaceAll(RegExp(r'\s+'), ' ').trim();
    final resultDt = DateTime(
      targetDate.year,
      targetDate.month,
      targetDate.day,
      hour,
      minute,
    );
    return _DateTimeExtraction(resultDt, remaining);
  }

  static String _normalizeSpokenNumbers(String text) {
    var out = text;

    // Handle "setengah juta" / "setengah ribu"
    out = out.replaceAllMapped(
      RegExp(r'\bsetengah\s+(juta|jt|ribu|rb)\b'),
      (m) => '0.5 ${m.group(1)}',
    );

    // Handle "sejuta", "seribu", "semiliar", "seratus"
    out = out.replaceAll(RegExp(r'\bsejuta\b'), '1 juta');
    out = out.replaceAll(RegExp(r'\bseribu\b'), '1 ribu');
    out = out.replaceAll(RegExp(r'\bsemiliar\b|\bsemilyar\b'), '1 miliar');
    out = out.replaceAll(RegExp(r'\bseratus\b'), '100');

    // Convert simple spoken numbers before multipliers, e.g., "dua ribu" -> "2 ribu"
    // Also handle "dua ratus ribu" -> "200 ribu", "lima puluh ribu" -> "50 ribu"
    for (final entry in _wordNumbers.entries) {
      out = out.replaceAllMapped(
        RegExp('\\b${entry.key}\\s+ratus\\b'),
        (_) => '${entry.value * 100}',
      );
      out = out.replaceAllMapped(
        RegExp('\\b${entry.key}\\s+puluh\\b'),
        (_) => '${entry.value * 10}',
      );
    }

    // Handle "dua ratus 50" / "100 50" -> combine adjacent hundreds+tens? Not needed often,
    // handle standalone word numbers before multipliers
    for (final entry in _wordNumbers.entries) {
      out = out.replaceAllMapped(
        RegExp('\\b${entry.key}\\b(?=\\s*(?:miliar|milyar|juta|jt|ribu|rb|ratus)\\b)'),
        (_) => '${entry.value}',
      );
    }

    return out;
  }

  static _AmountExtraction _extractAmount(String text) {
    // Match compound amount sequences like:
    // "67 juta 300 ribu", "1 juta 200 ribu", "15.200.000", "2 ribu", "250 ribu", "1.5 juta"
    final chunkPattern = RegExp(
      r'(?:rp\.?\s*)?(\d+(?:[.,]\d{3})+|\d+(?:[.,]\d+)?)\s*(miliar|milyar|juta|jt|ribu|rb|ratus)?\b',
    );

    final matches = chunkPattern.allMatches(text).toList();
    if (matches.isEmpty) {
      return _AmountExtraction(null, text);
    }

    // Group adjacent amount chunks (separated only by spaces or "dan")
    final groups = <List<RegExpMatch>>[];
    for (final m in matches) {
      if (groups.isEmpty) {
        groups.add([m]);
      } else {
        final prev = groups.last.last;
        final between = text.substring(prev.end, m.start).trim();
        if (between.isEmpty || between == 'dan' || between == ',') {
          groups.last.add(m);
        } else {
          groups.add([m]);
        }
      }
    }

    // Pick the group with the highest total value (or last group if tied)
    int? bestTotal;
    List<RegExpMatch>? bestGroup;

    for (final group in groups) {
      var groupTotal = 0;
      for (final m in group) {
        final numStr = m.group(1)!;
        final unit = m.group(2);
        final val = _parseNumberWithUnit(numStr, unit);
        groupTotal += val;
      }
      if (bestTotal == null || groupTotal >= bestTotal) {
        bestTotal = groupTotal;
        bestGroup = group;
      }
    }

    if (bestGroup == null || bestTotal == null || bestTotal <= 0) {
      return _AmountExtraction(null, text);
    }

    final start = bestGroup.first.start;
    final end = bestGroup.last.end;
    final remaining = '${text.substring(0, start)} ${text.substring(end)}'
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    return _AmountExtraction(bestTotal, remaining);
  }

  static int _parseNumberWithUnit(String numStr, String? unit) {
    final multiplier = unit != null ? (_multipliers[unit] ?? 1) : 1;

    // Check if thousand-separated, e.g. "15.200.000" or "50.000" or "1,200,000"
    final isThousandSeparated =
        RegExp(r'^\d{1,3}([.,]\d{3})+$').hasMatch(numStr);

    if (isThousandSeparated) {
      final clean = numStr.replaceAll(RegExp(r'[.,]'), '');
      final base = int.tryParse(clean) ?? 0;
      return base * multiplier;
    }

    // Otherwise, treat comma or dot as decimal (e.g., "1.5 juta" or "0,5 juta")
    final normalized = numStr.replaceAll(',', '.');
    final baseDouble = double.tryParse(normalized) ?? 0.0;
    return (baseDouble * multiplier).round();
  }

  static TransactionType _classifyType(String text) {
    // 1. Context-sensitive borrowing/lending rules
    // "temen saya pinjam uang" -> someone borrows from me -> EXPENSE
    if (RegExp(
      r'\b(teman|temen|dia|orang|adik|kakak|saudara|keluarga|tetangga|rekan|kawan)\s+(?:saya\s+|aku\s+)?(?:pinjam|pinjem|minjam|minjem|ngutang|hutang)\b',
    ).hasMatch(text)) {
      return TransactionType.expense;
    }

    // "temen saya bayar hutang" / "temen balikin uang" -> INCOME
    if (RegExp(
      r'\b(teman|temen|dia|orang|adik|kakak|saudara|rekan|kawan)\s+(?:saya\s+|aku\s+)?(?:bayar|balikin|mengembalikan|kembalikan)\s+(?:hutang|utang|uang|duit|pinjaman)\b',
    ).hasMatch(text)) {
      return TransactionType.income;
    }

    // "saya pinjem temen saya" -> I borrow from friend -> INCOME
    if (RegExp(
      r'\b(?:saya|aku|gue|gw)\s+(?:pinjam|pinjem|minjam|minjem|ngutang)\b',
    ).hasMatch(text)) {
      return TransactionType.income;
    }

    // "bayar hutang" / "nyicil" -> EXPENSE
    if (RegExp(
      r'\b(bayar|lunasi|melunasi|cicil|nyicil|transfer)\s+(?:hutang|utang|cicilan|tagihan|pinjaman)\b',
    ).hasMatch(text)) {
      return TransactionType.expense;
    }

    // 2. Strong income keywords
    const incomeKeywords = [
      'gajian',
      'gaji',
      'uang masuk',
      'dana masuk',
      'saldo masuk',
      'transfer masuk',
      'masuk ke rekening',
      'masuk rekening',
      'terima',
      'menerima',
      'diterima',
      'dapat',
      'mendapat',
      'dikasih',
      'diberi',
      'bonus',
      'tunjangan',
      'thr',
      'cair',
      'pencairan',
      'jualan',
      'jual',
      'laku',
      'pendapatan',
      'pemasukan',
      'pemasukkan',
      'profit',
      'untung',
      'omset',
      'omzet',
      'cashback',
      'refund',
      'hadiah',
      'komisi',
      'dividen',
    ];

    for (final kw in incomeKeywords) {
      if (RegExp('\\b${RegExp.escape(kw)}\\b').hasMatch(text)) {
        return TransactionType.income;
      }
    }

    // 3. Strong expense keywords
    const expenseKeywords = [
      'beli',
      'membeli',
      'bayar',
      'membayar',
      'belanja',
      'berbelanja',
      'transfer',
      'kirim',
      'mengirim',
      'keluar',
      'pengeluaran',
      'kasih',
      'memberi',
      'sedekah',
      'infak',
      'infaq',
      'donasi',
      'zakat',
      'tarik',
      'top up',
      'topup',
      'isi ulang',
      'pulsa',
      'bensin',
      'makan',
      'minum',
      'jajan',
      'ongkir',
      'parkir',
      'servis',
      'service',
      'tagihan',
      'listrik',
      'kuota',
      'sewa',
      'kontrakan',
      'kos',
      'hutang',
      'utang',
    ];

    for (final kw in expenseKeywords) {
      if (RegExp('\\b${RegExp.escape(kw)}\\b').hasMatch(text)) {
        return TransactionType.expense;
      }
    }

    return TransactionType.expense;
  }

  static String _cleanDescription(String text, TransactionType type) {
    var desc = text.trim();

    // Remove common leading filler words
    desc = desc.replaceAll(
      RegExp(r'^(?:saya|aku|gue|gw)\s+(?:telah|sudah|udah|baru|mau)?\s*'),
      '',
    );
    desc = desc.replaceAll(
      RegExp(r'^(?:telah|sudah|udah|sekarang|tadi)\s+'),
      '',
    );

    // Clean trailing "saya" when referring to "temen saya" -> "temen"
    desc = desc.replaceAllMapped(
      RegExp(r'\b(teman|temen)\s+saya\b'),
      (m) => m.group(1)!,
    );
    desc = desc.replaceAll(RegExp(r'\s+'), ' ').trim();

    if (desc.isEmpty) {
      return type == TransactionType.income ? 'Pemasukan' : 'Pengeluaran';
    }
    return desc;
  }
}

class _DateTimeExtraction {
  final DateTime dateTime;
  final String remainingText;

  _DateTimeExtraction(this.dateTime, this.remainingText);
}

class _AmountExtraction {
  final int? amount;
  final String remainingText;

  _AmountExtraction(this.amount, this.remainingText);
}
