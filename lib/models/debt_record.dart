enum DebtType {
  hutang,
  piutang;

  String get dbValue => name;

  /// hutang = saya meminjam (harus bayar kembali -> nanti pengeluaran)
  /// piutang = orang lain meminjam dari saya (harus dibayar ke saya -> nanti pemasukan)
  String get label => this == hutang ? 'Hutang Saya' : 'Piutang Teman';

  static DebtType fromDb(String? value) {
    return value == 'hutang' ? DebtType.hutang : DebtType.piutang;
  }
}

class DebtRecord {
  final int? id;
  final DebtType debtType;
  final String personName;
  final int amount;
  final String description;
  final DateTime createdAt;
  final bool isPaid;
  final DateTime? paidAt;
  /// Transaksi saat hutang/piutang dicatat.
  final int? transactionId;

  /// Transaksi pelunasan, bila dicatat ke kas.
  final int? settlementTransactionId;

  const DebtRecord({
    this.id,
    required this.debtType,
    required this.personName,
    required this.amount,
    required this.description,
    required this.createdAt,
    this.isPaid = false,
    this.paidAt,
    this.transactionId,
    this.settlementTransactionId,
  });

  DebtRecord copyWith({
    int? id,
    DebtType? debtType,
    String? personName,
    int? amount,
    String? description,
    DateTime? createdAt,
    bool? isPaid,
    DateTime? paidAt,
    int? transactionId,
    int? settlementTransactionId,
  }) {
    return DebtRecord(
      id: id ?? this.id,
      debtType: debtType ?? this.debtType,
      personName: personName ?? this.personName,
      amount: amount ?? this.amount,
      description: description ?? this.description,
      createdAt: createdAt ?? this.createdAt,
      isPaid: isPaid ?? this.isPaid,
      paidAt: paidAt ?? this.paidAt,
      transactionId: transactionId ?? this.transactionId,
      settlementTransactionId:
          settlementTransactionId ?? this.settlementTransactionId,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'debt_type': debtType.dbValue,
      'person_name': personName,
      'amount': amount,
      'description': description,
      'created_at': createdAt.millisecondsSinceEpoch,
      'is_paid': isPaid ? 1 : 0,
      'paid_at': paidAt?.millisecondsSinceEpoch,
      'transaction_id': transactionId,
      'settlement_transaction_id': settlementTransactionId,
    };
  }

  factory DebtRecord.fromMap(Map<String, Object?> map) {
    return DebtRecord(
      id: map['id'] as int?,
      debtType: DebtType.fromDb(map['debt_type'] as String?),
      personName: map['person_name'] as String? ?? 'Teman',
      amount: (map['amount'] as num).toInt(),
      description: map['description'] as String? ?? '',
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (map['created_at'] as num).toInt(),
      ),
      isPaid: ((map['is_paid'] as num?)?.toInt() ?? 0) == 1,
      paidAt: map['paid_at'] != null
          ? DateTime.fromMillisecondsSinceEpoch((map['paid_at'] as num).toInt())
          : null,
      transactionId: map['transaction_id'] as int?,
      settlementTransactionId: map['settlement_transaction_id'] as int?,
    );
  }
}
