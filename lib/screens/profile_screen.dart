import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/cash_provider.dart';
import '../services/voice_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/export_csv_sheet.dart';
import '../widgets/export_pdf_sheet.dart';
import 'budgets_screen.dart';
import 'debts_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const List<Map<String, String>> _voiceExamples = [
    {
      'command': 'saya beli bakso 2 ribu',
      'result': 'Pengeluaran • Rp 2.000 • Makan & Minum',
    },
    {
      'command': 'saya transfer uang kemarin jam 3 sore 3 juta',
      'result': 'Pengeluaran • Rp 3.000.000 • Kemarin 15:00',
    },
    {
      'command': 'hari ini saya telah gajian 15.200.000',
      'result': 'Pemasukan • Rp 15.200.000 • Gaji',
    },
    {
      'command': 'saya pinjem temen saya 250 ribu',
      'result': 'Pemasukan • Rp 250.000 • Hutang Saya',
    },
    {
      'command': 'temen saya pinjam uang kemarin 1 juta 200 ribu',
      'result': 'Pengeluaran • Rp 1.200.000 • Piutang Teman',
    },
    {
      'command': 'ganti saldo awal menjadi 67 juta 300 ribu',
      'result': 'Ubah Saldo Awal • Rp 67.300.000',
    },
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<VoiceService>().checkIndonesianVoiceSupport();
      }
    });
  }

  Future<void> _editProfileName(CashProvider provider) async {
    final controller = TextEditingController(text: provider.profileName);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ubah Nama Kas / Profil'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Nama Kas / Usaha',
            hintText: 'Contoh: Kas Pribadi, Warung Budi',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (result != null) {
      await provider.setProfileName(result);
    }
  }

  Future<void> _handleDownloadModel(VoiceService voice) async {
    final triggered = await voice.downloadIndonesianVoiceModel();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 5),
        content: Text(
          triggered
              ? 'Permintaan unduhan Bahasa Indonesia (id-ID) telah dikirim ke sistem Android.'
              : 'Membuka Pengaturan Suara HP. Silakan unduh paket Bahasa Indonesia (id-ID).',
        ),
      ),
    );
  }

  Future<void> _handleBackup(CashProvider provider) async {
    try {
      await provider.backupDatabase();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal backup database: $e')),
      );
    }
  }

  Future<void> _handleRestore(CashProvider provider) async {
    final okConfirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore Database SQLite?'),
        content: const Text(
          'Data saat ini akan diganti dengan file backup (.db) yang Anda pilih.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Pilih File .db'),
          ),
        ],
      ),
    );
    if (okConfirm != true || !mounted) return;

    try {
      final restored = await provider.restoreDatabase();
      if (!mounted) return;
      if (restored) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Database berhasil dipulihkan!'),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal restore database: $e')),
      );
    }
  }

  Future<void> _setupPin(CashProvider provider) async {
    final pinController = TextEditingController();
    final pin = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(provider.pinEnabled ? 'Ganti PIN (4 Digit)' : 'Aktifkan PIN (4 Digit)'),
        content: TextField(
          controller: pinController,
          autofocus: true,
          keyboardType: TextInputType.number,
          obscureText: true,
          maxLength: 4,
          decoration: const InputDecoration(
            labelText: 'Masukkan 4 digit angka',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, pinController.text.trim()),
            child: const Text('Simpan PIN'),
          ),
        ],
      ),
    );
    pinController.dispose();

    if (pin == null) return;
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PIN harus terdiri dari tepat 4 digit angka.')),
      );
      return;
    }

    await provider.enablePin(pin);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Kunci PIN 4 digit aktif.')),
    );
  }

  Future<void> _pickReminderTime(CashProvider provider) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: provider.reminderHour,
        minute: provider.reminderMinute,
      ),
    );
    if (picked == null) return;
    final ok = await provider.setReminder(
      enabled: true,
      hour: picked.hour,
      minute: picked.minute,
    );
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Izin notifikasi ditolak. Pengingat harian tidak diaktifkan.',
          ),
        ),
      );
      return;
    }
    final hh = picked.hour.toString().padLeft(2, '0');
    final mm = picked.minute.toString().padLeft(2, '0');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Pengingat harian diatur ke jam $hh:$mm.')),
    );
  }

  void _showCreditsDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kredit & Lisensi'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Kasku v2.0.0',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            SizedBox(height: 6),
            Text('Aplikasi catatan kas masuk & keluar berbasis suara (offline SQLite).'),
            SizedBox(height: 12),
            Text(
              'Dibuat oleh:',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 2),
            Text('Hendi & Zanur'),
            SizedBox(height: 12),
            Text(
              'Lisensi:',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 2),
            Text('Hak cipta © 2026 Hendi & Zanur.\nSeluruh hak dilindungi.'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmClearAllData(CashProvider provider) async {
    final step1 = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Semua Data?'),
        content: const Text(
          'Semua transaksi, saldo awal, dan hutang/piutang akan dihapus permanen dari SQLite.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Lanjutkan'),
          ),
        ],
      ),
    );
    if (step1 != true || !mounted) return;

    final step2 = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Konfirmasi Terakhir'),
        content: const Text(
          'Yakin ingin mengosongkan seluruh catatan kas? Tindakan ini tidak bisa dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Ya, Hapus Semua'),
          ),
        ],
      ),
    );
    if (step2 != true || !mounted) return;

    await provider.clearAllData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Seluruh data kas berhasil dihapus.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cashProvider = context.watch<CashProvider>();
    final voice = context.watch<VoiceService>();
    final palette = AppThemes.paletteOf(context);
    final primary = Theme.of(context).colorScheme.primary;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final support = voice.voiceSupport;
    final initials = cashProvider.profileName.isNotEmpty
        ? cashProvider.profileName
            .trim()
            .split(RegExp(r'\s+'))
            .take(2)
            .map((w) => w.isNotEmpty ? w[0].toUpperCase() : '')
            .join()
        : 'K';
    final reminderLabel =
        '${cashProvider.reminderHour.toString().padLeft(2, '0')}:${cashProvider.reminderMinute.toString().padLeft(2, '0')}';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
      children: [
        // 1. Identitas Kas (Lokal)
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: palette.cardBorder),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: palette.cardGradient,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    initials,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cashProvider.profileName,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Penyimpanan Lokal SQLite • IDR (Rp)',
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => _editProfileName(cashProvider),
                  tooltip: 'Ubah Nama',
                  icon: const Icon(Icons.edit_outlined),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // 2. Pilihan Tema Estetik
        const _SectionTitle(title: 'Tema Tampilan'),
        Row(
          children: [
            Expanded(
              child: _ThemePreviewCard(
                type: AppThemeType.light,
                selected: cashProvider.themeType == AppThemeType.light,
                previewGradient: AppThemes.lightPalette.cardGradient,
                previewBg: const Color(0xFFF6FAF9),
                onTap: () => cashProvider.setThemeType(AppThemeType.light),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ThemePreviewCard(
                type: AppThemeType.dark,
                selected: cashProvider.themeType == AppThemeType.dark,
                previewGradient: AppThemes.darkPalette.cardGradient,
                previewBg: const Color(0xFF0B1220),
                onTap: () => cashProvider.setThemeType(AppThemeType.dark),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ThemePreviewCard(
                type: AppThemeType.pinkPlum,
                selected: cashProvider.themeType == AppThemeType.pinkPlum,
                previewGradient: AppThemes.pinkPlumPalette.cardGradient,
                previewBg: const Color(0xFFFDF2F6),
                onTap: () => cashProvider.setThemeType(AppThemeType.pinkPlum),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // 3. Fitur Keuangan (Hutang/Piutang & Anggaran)
        const _SectionTitle(title: 'Fitur Keuangan'),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: palette.cardBorder),
          ),
          child: Column(
            children: [
              ListTile(
                leading: Icon(Icons.pie_chart_outline_rounded, color: primary),
                title: Text(
                  'Anggaran Bulanan (${cashProvider.budgets.length} kategori)',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  cashProvider.budgetAlerts.isNotEmpty
                      ? '${cashProvider.budgetAlerts.length} kategori mendekati/melewati batas!'
                      : 'Atur batas pengeluaran & peringatan dini otomatis.',
                  style: TextStyle(
                    fontSize: 12,
                    color: cashProvider.budgetAlerts.isNotEmpty
                        ? palette.expenseColor
                        : null,
                  ),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const BudgetsScreen()),
                ),
              ),
              Divider(height: 1, color: palette.cardBorder),
              ListTile(
                leading: Icon(Icons.swap_horiz_rounded, color: primary),
                title: Text(
                  'Hutang & Piutang (${cashProvider.unpaidDebtCount} aktif)',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  'Piutang: ${AppFormatters.formatRupiah(cashProvider.unpaidPiutangTotal)} • Hutang: ${AppFormatters.formatRupiah(cashProvider.unpaidHutangTotal)}',
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const DebtsScreen()),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 4. Aksesibilitas, Keamanan & Pengingat
        const _SectionTitle(title: 'Aksesibilitas, Keamanan & Pengingat'),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: palette.cardBorder),
          ),
          child: Column(
            children: [
              SwitchListTile(
                secondary: Icon(Icons.text_fields_rounded, color: primary),
                title: const Text(
                  'Mode Huruf Besar (Ramah Lansia)',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  cashProvider.largeTextMode ? 'Aktif (1.2×)' : 'Normal',
                  style: const TextStyle(fontSize: 12),
                ),
                value: cashProvider.largeTextMode,
                onChanged: (val) => cashProvider.setLargeTextMode(val),
              ),
              Divider(height: 1, color: palette.cardBorder),
              SwitchListTile(
                secondary: Icon(Icons.lock_outline_rounded, color: primary),
                title: const Text(
                  'Kunci Aplikasi (PIN 4 Digit)',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  cashProvider.pinEnabled ? 'Aktif' : 'Nonaktif',
                  style: const TextStyle(fontSize: 12),
                ),
                value: cashProvider.pinEnabled,
                onChanged: (val) async {
                  if (val) {
                    await _setupPin(cashProvider);
                  } else {
                    await cashProvider.disablePin();
                  }
                },
              ),
              if (cashProvider.pinEnabled)
                ListTile(
                  dense: true,
                  leading: const SizedBox(width: 24),
                  title: const Text('Ganti PIN'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _setupPin(cashProvider),
                ),
              Divider(height: 1, color: palette.cardBorder),
              SwitchListTile(
                secondary:
                    Icon(Icons.notifications_active_outlined, color: primary),
                title: const Text(
                  'Pengingat Harian',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  cashProvider.reminderEnabled
                      ? 'Aktif setiap jam $reminderLabel'
                      : 'Nonaktif',
                  style: const TextStyle(fontSize: 12),
                ),
                value: cashProvider.reminderEnabled,
                onChanged: (val) async {
                  final messenger = ScaffoldMessenger.of(context);
                  final ok = await cashProvider.setReminder(
                    enabled: val,
                    hour: cashProvider.reminderHour,
                    minute: cashProvider.reminderMinute,
                  );
                  if (!mounted) return;
                  if (val && !ok) {
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Izin notifikasi ditolak. Pengingat harian dinonaktifkan.',
                        ),
                      ),
                    );
                  }
                },
              ),
              if (cashProvider.reminderEnabled)
                ListTile(
                  dense: true,
                  leading: const SizedBox(width: 24),
                  title: Text('Atur Jam Pengingat ($reminderLabel)'),
                  trailing: const Icon(Icons.access_time_rounded),
                  onTap: () => _pickReminderTime(cashProvider),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 5. Status Voice Input Bahasa Indonesia (id-ID)
        const _SectionTitle(title: 'Voice Input Bahasa Indonesia (id-ID)'),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: palette.cardBorder),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (voice.isCheckingSupport)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 10),
                        Text('Memeriksa dukungan suara id-ID perangkat...'),
                      ],
                    ),
                  )
                else if (support != null) ...[
                  _StatusBadgeRow(support: support),
                  const SizedBox(height: 8),
                  Text(support.message, style: const TextStyle(fontSize: 13)),
                  if (support.installedLocales.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Bahasa offline terpasang: ${support.installedLocales.join(', ')}',
                      style: TextStyle(fontSize: 11, color: muted),
                    ),
                  ],
                ] else
                  const Text(
                    'Tekan "Cek Ulang" untuk memeriksa ketersediaan paket bahasa offline id-ID di perangkat ini.',
                    style: TextStyle(fontSize: 13),
                  ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: voice.isCheckingSupport
                          ? null
                          : () => voice.checkIndonesianVoiceSupport(
                                requestPermission: true,
                              ),
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Cek Ulang'),
                    ),
                    if (support != null && support.needsDownload)
                      FilledButton.icon(
                        onPressed: () => _handleDownloadModel(voice),
                        icon: const Icon(Icons.download_rounded, size: 18),
                        label: const Text('Download & Install id-ID'),
                      ),
                    OutlinedButton.icon(
                      onPressed: voice.openOfflineSpeechSettings,
                      icon: const Icon(Icons.settings_voice_rounded, size: 18),
                      label: const Text('Pengaturan Suara'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // 6. Export, Backup & Restore SQLite
        const _SectionTitle(title: 'Export, Backup & Kelola Data'),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: palette.cardBorder),
          ),
          child: Column(
            children: [
              ListTile(
                leading: Icon(Icons.picture_as_pdf_outlined, color: primary),
                title: const Text(
                  'Export Laporan PDF Siap Cetak',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Berlogo Kasku & kop nama kas. Simpan ke Download/Kasku atau bagikan.',
                  style: TextStyle(fontSize: 12),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => ExportPdfSheet.show(context),
              ),
              Divider(height: 1, color: palette.cardBorder),
              ListTile(
                leading: Icon(Icons.file_download_outlined, color: primary),
                title: const Text(
                  'Export Laporan CSV & Bagikan',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Harian, Bulanan, Tahunan, atau Semua Transaksi.',
                  style: TextStyle(fontSize: 12),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => ExportCsvSheet.show(context),
              ),
              Divider(height: 1, color: palette.cardBorder),
              ListTile(
                leading: Icon(Icons.cloud_upload_outlined, color: primary),
                title: const Text(
                  'Backup Database SQLite (.db)',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Simpan ke Drive / kirim ke WA atau Telegram untuk pindah HP.',
                  style: TextStyle(fontSize: 12),
                ),
                trailing: const Icon(Icons.share_rounded, size: 20),
                onTap: () => _handleBackup(cashProvider),
              ),
              Divider(height: 1, color: palette.cardBorder),
              ListTile(
                leading: Icon(Icons.restore_rounded, color: primary),
                title: const Text(
                  'Restore Database SQLite (.db)',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Pulihkan seluruh data dari file backup sebelumnya.',
                  style: TextStyle(fontSize: 12),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _handleRestore(cashProvider),
              ),
              Divider(height: 1, color: palette.cardBorder),
              ListTile(
                leading:
                    const Icon(Icons.delete_forever_outlined, color: Colors.red),
                title: const Text(
                  'Hapus Semua Data Kas',
                  style:
                      TextStyle(color: Colors.red, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Menghapus seluruh transaksi, saldo awal, & hutang/piutang.',
                  style: TextStyle(fontSize: 12),
                ),
                onTap: () => _confirmClearAllData(cashProvider),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 7. Panduan Contoh Perintah Suara
        const _SectionTitle(title: 'Panduan Perintah Suara'),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: palette.cardBorder),
          ),
          child: Column(
            children: _voiceExamples.map((item) {
              return ListTile(
                dense: true,
                leading: Icon(Icons.mic_none_rounded, color: primary),
                title: Text(
                  '"${item['command']}"',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                subtitle: Text(
                  item['result']!,
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 16),

        // 8. Kredit & Lisensi
        const _SectionTitle(title: 'Tentang Aplikasi'),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: palette.cardBorder),
          ),
          child: ListTile(
            leading: Icon(Icons.info_outline_rounded, color: primary),
            title: const Text(
              'Kredit & Lisensi',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              'Dibuat oleh Hendi & Zanur • Kasku v2.0.0',
              style: TextStyle(fontSize: 12, color: muted),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: _showCreditsDialog,
          ),
        ),
        const SizedBox(height: 16),

        Center(
          child: Text(
            'Kasku v2.0.0 • Dibuat oleh Hendi & Zanur',
            style: TextStyle(fontSize: 12, color: muted),
          ),
        ),
      ],
    );
  }
}

class _ThemePreviewCard extends StatelessWidget {
  final AppThemeType type;
  final bool selected;
  final LinearGradient previewGradient;
  final Color previewBg;
  final VoidCallback onTap;

  const _ThemePreviewCard({
    required this.type,
    required this.selected,
    required this.previewGradient,
    required this.previewBg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppThemes.paletteOf(context);
    final primary = Theme.of(context).colorScheme.primary;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? primary : palette.cardBorder,
            width: selected ? 2.2 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: primary.withOpacity(0.2),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Column(
          children: [
            Container(
              height: 44,
              decoration: BoxDecoration(
                color: previewBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.black12),
              ),
              padding: const EdgeInsets.all(5),
              child: Container(
                decoration: BoxDecoration(
                  gradient: previewGradient,
                  borderRadius: BorderRadius.circular(7),
                ),
                alignment: Alignment.topRight,
                padding: const EdgeInsets.all(3),
                child: selected
                    ? const Icon(
                        Icons.check_circle_rounded,
                        size: 14,
                        color: Colors.white,
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              type.label,
              style: TextStyle(
                fontWeight: selected ? FontWeight.bold : FontWeight.w600,
                fontSize: 12,
                color: selected ? primary : null,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;

  const _SectionTitle({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 6),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      ),
    );
  }
}

class _StatusBadgeRow extends StatelessWidget {
  final IndonesianVoiceSupport support;

  const _StatusBadgeRow({required this.support});

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color fg;
    final IconData icon;
    final String label;

    if (!support.isAvailable) {
      bg = Colors.red.shade50;
      fg = Colors.red.shade800;
      icon = Icons.error_outline;
      label = 'Speech Recognition Tidak Tersedia';
    } else if (support.isIndonesianInstalled) {
      bg = Colors.green.shade50;
      fg = Colors.green.shade800;
      icon = Icons.check_circle_outline;
      label = 'id-ID Offline Terpasang';
    } else if (support.isIndonesianPending) {
      bg = Colors.blue.shade50;
      fg = Colors.blue.shade800;
      icon = Icons.downloading_rounded;
      label = 'Sedang Mengunduh id-ID...';
    } else if (support.needsDownload) {
      bg = Colors.amber.shade50;
      fg = Colors.amber.shade900;
      icon = Icons.download_for_offline_outlined;
      label = 'id-ID Tersedia untuk Diunduh';
    } else {
      bg = Theme.of(context).colorScheme.surfaceContainerHighest;
      fg = Theme.of(context).colorScheme.onSurfaceVariant;
      icon = Icons.info_outline;
      label = 'Perlu Cek Manual di Pengaturan HP';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: fg, size: 18),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
