import 'package:intl/intl.dart';

class AppFormatters {
  static final NumberFormat _currency = NumberFormat.decimalPattern('id_ID');

  static const List<String> _monthsId = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static String formatRupiah(int amount, {bool withSign = false}) {
    final absVal = _currency.format(amount.abs());
    if (amount < 0) return '-Rp $absVal';
    if (withSign && amount > 0) return '+Rp $absVal';
    return 'Rp $absVal';
  }

  static String formatDateOnly(DateTime dt) {
    final month = _monthsId[dt.month - 1];
    return '${dt.day} $month ${dt.year}';
  }

  static String formatMonthYear(DateTime dt) {
    final month = _monthsId[dt.month - 1];
    return '$month ${dt.year}';
  }

  static String formatDateTime(DateTime dt) {
    return '${formatDateOnly(dt)}, ${formatTimeOnly(dt)}';
  }

  static String formatTimeOnly(DateTime dt) {
    return DateFormat('HH:mm').format(dt);
  }
}
