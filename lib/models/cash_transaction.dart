import 'cash_category.dart';

enum TransactionType {
  income,
  expense;

  String get dbValue => name;

  String get label => this == income ? 'Pemasukan' : 'Pengeluaran';

  static TransactionType fromDb(String value) {
    return value == 'income' ? TransactionType.income : TransactionType.expense;
  }
}

class CashTransaction {
  final int? id;
  final TransactionType type;
  final int amount;
  final String description;
  final CashCategory category;
  final DateTime transactionAt;
  final String? rawInput;
  final DateTime createdAt;

  CashTransaction({
    this.id,
    required this.type,
    required this.amount,
    required this.description,
    this.category = CashCategory.lainnya,
    required this.transactionAt,
    this.rawInput,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  CashTransaction copyWith({
    int? id,
    TransactionType? type,
    int? amount,
    String? description,
    CashCategory? category,
    DateTime? transactionAt,
    String? rawInput,
    DateTime? createdAt,
  }) {
    return CashTransaction(
      id: id ?? this.id,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      description: description ?? this.description,
      category: category ?? this.category,
      transactionAt: transactionAt ?? this.transactionAt,
      rawInput: rawInput ?? this.rawInput,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'type': type.dbValue,
      'amount': amount,
      'description': description,
      'category': category.dbValue,
      'transaction_at': transactionAt.millisecondsSinceEpoch,
      'raw_input': rawInput,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  factory CashTransaction.fromMap(Map<String, Object?> map) {
    return CashTransaction(
      id: map['id'] as int?,
      type: TransactionType.fromDb(map['type'] as String),
      amount: (map['amount'] as num).toInt(),
      description: map['description'] as String,
      category: CashCategory.fromDb(map['category'] as String?),
      transactionAt: DateTime.fromMillisecondsSinceEpoch(
        (map['transaction_at'] as num).toInt(),
      ),
      rawInput: map['raw_input'] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num).toInt(),
      ),
    );
  }
}
