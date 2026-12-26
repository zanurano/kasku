import 'package:test/test.dart';
import 'package:kasku/models/cash_transaction.dart';
import 'package:kasku/services/indonesian_cash_parser.dart';

void main() {
  final fixedNow = DateTime(2026, 12, 17, 10, 30);

  group('IndonesianCashParser - User Examples', () {
    test('1. saya beli bakso 2 ribu', () {
      final result = IndonesianCashParser.parse(
        'saya beli bakso 2 ribu',
        now: fixedNow,
      );
      expect(result.intent, CommandIntent.transaction);
      expect(result.type, TransactionType.expense);
      expect(result.amount, 2000);
      expect(result.transactionAt, fixedNow);
      expect(result.description, 'beli bakso');
    });

    test('2. saya bayar hutang ke temen saya 3 juta', () {
      final result = IndonesianCashParser.parse(
        'saya bayar hutang ke temen saya 3 juta',
        now: fixedNow,
      );
      expect(result.intent, CommandIntent.transaction);
      expect(result.type, TransactionType.expense);
      expect(result.amount, 3000000);
      expect(result.transactionAt, fixedNow);
      expect(result.description, 'bayar hutang ke temen');
    });

    test('3. saya transfer uang kemarin jam 3 sore 3 juta', () {
      final result = IndonesianCashParser.parse(
        'saya transfer uang kemarin jam 3 sore 3 juta',
        now: fixedNow,
      );
      expect(result.intent, CommandIntent.transaction);
      expect(result.type, TransactionType.expense);
      expect(result.amount, 3000000);
      expect(result.transactionAt, DateTime(2026, 12, 16, 15, 0));
      expect(result.description, 'transfer uang');
    });

    test('4. hari ini saya telah gajian 15.200.000', () {
      final result = IndonesianCashParser.parse(
        'hari ini saya telah gajian 15.200.000',
        now: fixedNow,
      );
      expect(result.intent, CommandIntent.transaction);
      expect(result.type, TransactionType.income);
      expect(result.amount, 15200000);
      expect(result.transactionAt, fixedNow);
      expect(result.description, 'gajian');
    });

    test('5. ada uang masuk ke rekening 200 ribu', () {
      final result = IndonesianCashParser.parse(
        'ada uang masuk ke rekening 200 ribu',
        now: fixedNow,
      );
      expect(result.intent, CommandIntent.transaction);
      expect(result.type, TransactionType.income);
      expect(result.amount, 200000);
      expect(result.transactionAt, fixedNow);
      expect(result.description, contains('uang masuk'));
    });

    test('6. saya pinjem temen saya 250 ribu', () {
      final result = IndonesianCashParser.parse(
        'saya pinjem temen saya 250 ribu',
        now: fixedNow,
      );
      expect(result.intent, CommandIntent.transaction);
      expect(result.type, TransactionType.income);
      expect(result.amount, 250000);
      expect(result.transactionAt, fixedNow);
      expect(result.description, contains('pinjem'));
    });

    test('7. saya belanja di supermarket 670 ribu', () {
      final result = IndonesianCashParser.parse(
        'saya belanja di supermarket 670 ribu',
        now: fixedNow,
      );
      expect(result.intent, CommandIntent.transaction);
      expect(result.type, TransactionType.expense);
      expect(result.amount, 670000);
      expect(result.transactionAt, fixedNow);
      expect(result.description, 'belanja di supermarket');
    });

    test('8. temen saya pinjam uang kemarin 1 juta 200 ribu', () {
      final result = IndonesianCashParser.parse(
        'temen saya pinjam uang kemarin 1 juta 200 ribu',
        now: fixedNow,
      );
      expect(result.intent, CommandIntent.transaction);
      expect(result.type, TransactionType.expense);
      expect(result.amount, 1200000);
      expect(result.transactionAt, DateTime(2026, 12, 16, 10, 30));
      expect(result.description, 'temen pinjam uang');
    });

    test('9. ganti saldo awal menjadi 67 juta 300 ribu', () {
      final result = IndonesianCashParser.parse(
        'ganti saldo awal menjadi 67 juta 300 ribu',
        now: fixedNow,
      );
      expect(result.intent, CommandIntent.setOpeningBalance);
      expect(result.amount, 67300000);
      expect(result.transactionAt, fixedNow);
    });
  });

  group('IndonesianCashParser - Additional Edge Cases', () {
    test('spoken words: dua juta lima ratus ribu & jam 8 malam', () {
      final result = IndonesianCashParser.parse(
        'beli laptop kemarin jam 8 malam 2 juta lima ratus ribu',
        now: fixedNow,
      );
      expect(result.type, TransactionType.expense);
      expect(result.amount, 2500000);
      expect(result.transactionAt, DateTime(2026, 12, 16, 20, 0));
    });

    test('decimal juta: 1,5 juta', () {
      final result = IndonesianCashParser.parse(
        'dapat bonus 1,5 juta',
        now: fixedNow,
      );
      expect(result.type, TransactionType.income);
      expect(result.amount, 1500000);
    });

    test('temen bayar hutang -> income', () {
      final result = IndonesianCashParser.parse(
        'temen saya bayar hutang 500 ribu',
        now: fixedNow,
      );
      expect(result.type, TransactionType.income);
      expect(result.amount, 500000);
    });
  });
}
