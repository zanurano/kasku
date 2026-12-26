enum CashCategory {
  makanMinum,
  belanja,
  transportasi,
  tagihan,
  hutangPiutang,
  gaji,
  pendapatanLain,
  lainnya;

  String get dbValue => name;

  String get label {
    switch (this) {
      case CashCategory.makanMinum:
        return 'Makan & Minum';
      case CashCategory.belanja:
        return 'Belanja';
      case CashCategory.transportasi:
        return 'Transportasi';
      case CashCategory.tagihan:
        return 'Tagihan';
      case CashCategory.hutangPiutang:
        return 'Hutang/Piutang';
      case CashCategory.gaji:
        return 'Gaji';
      case CashCategory.pendapatanLain:
        return 'Pendapatan Lain';
      case CashCategory.lainnya:
        return 'Lainnya';
    }
  }

  static CashCategory fromDb(String? value) {
    for (final c in CashCategory.values) {
      if (c.name == value) return c;
    }
    return CashCategory.lainnya;
  }
}
