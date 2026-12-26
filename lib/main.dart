import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'providers/cash_provider.dart';
import 'screens/dashboard_screen.dart';
import 'screens/history_screen.dart';
import 'screens/pin_lock_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/reports_screen.dart';
import 'screens/splash_screen.dart';
import 'services/voice_service.dart';
import 'theme/app_theme.dart';
import 'widgets/command_input_sheet.dart';
import 'widgets/export_csv_sheet.dart';
import 'widgets/export_pdf_sheet.dart';
import 'widgets/initial_balance_sheet.dart';
import 'widgets/onboarding_tooltip_overlay.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const KaskuApp());
}

class KaskuApp extends StatelessWidget {
  const KaskuApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => CashProvider()..loadAll()),
        ChangeNotifierProvider(create: (_) => VoiceService()),
      ],
      child: Consumer<CashProvider>(
        builder: (context, cashProvider, _) {
          return MaterialApp(
            title: 'Kasku',
            debugShowCheckedModeBanner: false,
            theme: AppThemes.build(cashProvider.themeType),
            builder: (context, child) {
              final mq = MediaQuery.of(context);
              return MediaQuery(
                data: mq.copyWith(
                  textScaler: cashProvider.largeTextMode
                      ? const TextScaler.linear(1.2)
                      : mq.textScaler,
                ),
                child: child ?? const SizedBox.shrink(),
              );
            },
            home: const SplashScreen(nextScreen: HomeShell()),
          );
        },
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _currentIndex = 0;
  bool _initialPromptShown = false;
  bool _tourShown = false;

  final GlobalKey _homeKey = GlobalKey();
  final GlobalKey _historyKey = GlobalKey();
  final GlobalKey _micKey = GlobalKey();
  final GlobalKey _reportsKey = GlobalKey();
  final GlobalKey _profileKey = GlobalKey();
  final GlobalKey _bacakanKey = GlobalKey();

  static const _titles = [
    'Kasku Harian',
    'Riwayat Transaksi',
    'Laporan Kas',
    'Profil & Pengaturan',
  ];

  late final List<Widget> _pages = [
    DashboardScreen(bacakanKey: _bacakanKey),
    const HistoryScreen(),
    const ReportsScreen(),
    const ProfileScreen(),
  ];

  void _maybeShowTour(CashProvider cashProvider) {
    if (_tourShown || !cashProvider.shouldShowOnboardingTour) return;
    _tourShown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || OnboardingTooltipTour.isShowing) return;
      OnboardingTooltipTour.show(
        context: context,
        steps: [
          TooltipTourStep(
            targetKey: _micKey,
            icon: Icons.mic_rounded,
            title: 'Catat Kas dengan Suara',
            description:
                'Tekan tombol mic ini untuk mencatat pemasukan, pengeluaran, hutang/piutang, atau ubah saldo awal cukup dengan berbicara Bahasa Indonesia.',
          ),
          TooltipTourStep(
            targetKey: _bacakanKey,
            icon: Icons.volume_up_rounded,
            title: 'Tombol Bacakan Ringkasan',
            description:
                'Tekan tombol "Bacakan" agar aplikasi membacakan Saldo Awal, Pemasukan, Pengeluaran, dan Saldo Akhir hari ini dengan suara Bahasa Indonesia.',
          ),
          TooltipTourStep(
            targetKey: _homeKey,
            icon: Icons.home_rounded,
            title: 'Beranda',
            description:
                'Pantau Saldo Awal, Pemasukan, Pengeluaran, Selisih, dan Saldo Akhir harian Anda secara langsung di sini.',
          ),
          TooltipTourStep(
            targetKey: _historyKey,
            icon: Icons.history_rounded,
            title: 'Riwayat Transaksi',
            description:
                'Cari dan filter semua transaksi berdasarkan tanggal, jenis, atau kategori. Anda juga bisa mengedit dan menghapus transaksi.',
          ),
          TooltipTourStep(
            targetKey: _reportsKey,
            icon: Icons.bar_chart_rounded,
            title: 'Laporan & Export CSV',
            description:
                'Lihat grafik perbandingan, ringkasan Harian/Bulanan/Tahunan, lalu Export & Bagikan CSV ke Excel, Google Sheets, WA, atau Telegram.',
          ),
          TooltipTourStep(
            targetKey: _profileKey,
            icon: Icons.person_rounded,
            title: 'Profil & Pengaturan',
            description:
                'Ganti tema (Terang, Gelap, Pink Plum), kelola Hutang/Piutang, PIN, Pengingat Harian, Backup/Restore SQLite, dan cek bahasa suara id-ID.',
          ),
        ],
        onComplete: () => cashProvider.completeOnboardingTour(),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final cashProvider = context.watch<CashProvider>();
    if (cashProvider.isLocked) {
      return const PinLockScreen();
    }
    if (!_initialPromptShown && cashProvider.shouldShowInitialBalancePrompt) {
      _initialPromptShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await InitialBalanceSheet.show(context);
        if (mounted) {
          _maybeShowTour(cashProvider);
        }
      });
    } else if (!cashProvider.shouldShowInitialBalancePrompt &&
        cashProvider.shouldShowOnboardingTour) {
      _maybeShowTour(cashProvider);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _titles[_currentIndex],
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          if (_currentIndex == 2) ...[
            IconButton(
              onPressed: () => ExportPdfSheet.show(context),
              tooltip: 'Export PDF Siap Cetak',
              icon: const Icon(Icons.picture_as_pdf_outlined),
            ),
            IconButton(
              onPressed: () => ExportCsvSheet.show(context),
              tooltip: 'Export & Bagikan CSV',
              icon: const Icon(Icons.file_download_outlined),
            ),
          ],
        ],
      ),
      body: _pages[_currentIndex],
      bottomNavigationBar: _PremiumBottomBar(
        currentIndex: _currentIndex,
        homeKey: _homeKey,
        historyKey: _historyKey,
        micKey: _micKey,
        reportsKey: _reportsKey,
        profileKey: _profileKey,
        onSelect: (index) => setState(() => _currentIndex = index),
        onMicPressed: () => CommandInputSheet.show(
          context,
          startWithVoice: true,
        ),
      ),
    );
  }
}

class _PremiumBottomBar extends StatelessWidget {
  final int currentIndex;
  final GlobalKey homeKey;
  final GlobalKey historyKey;
  final GlobalKey micKey;
  final GlobalKey reportsKey;
  final GlobalKey profileKey;
  final ValueChanged<int> onSelect;
  final VoidCallback onMicPressed;

  const _PremiumBottomBar({
    required this.currentIndex,
    required this.homeKey,
    required this.historyKey,
    required this.micKey,
    required this.reportsKey,
    required this.profileKey,
    required this.onSelect,
    required this.onMicPressed,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppThemes.paletteOf(context);
    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;

    return Container(
      decoration: BoxDecoration(
        color: palette.navBarBackground,
        border: Border(
          top: BorderSide(color: palette.navBarBorder, width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(
              Theme.of(context).brightness == Brightness.dark ? 0.35 : 0.06,
            ),
            blurRadius: 18,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Row(
                children: [
                  Expanded(
                    child: _NavItem(
                      key: homeKey,
                      icon: Icons.home_outlined,
                      activeIcon: Icons.home_rounded,
                      label: 'Beranda',
                      selected: currentIndex == 0,
                      onTap: () => onSelect(0),
                    ),
                  ),
                  Expanded(
                    child: _NavItem(
                      key: historyKey,
                      icon: Icons.history_outlined,
                      activeIcon: Icons.history_rounded,
                      label: 'Riwayat',
                      selected: currentIndex == 1,
                      onTap: () => onSelect(1),
                    ),
                  ),
                  SizedBox(
                    width: 80,
                    child: InkWell(
                      onTap: onMicPressed,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(height: 29),
                            const SizedBox(height: 2),
                            Text(
                              'Suara',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: _NavItem(
                      key: reportsKey,
                      icon: Icons.bar_chart_outlined,
                      activeIcon: Icons.bar_chart_rounded,
                      label: 'Laporan',
                      selected: currentIndex == 2,
                      onTap: () => onSelect(2),
                    ),
                  ),
                  Expanded(
                    child: _NavItem(
                      key: profileKey,
                      icon: Icons.person_outline_rounded,
                      activeIcon: Icons.person_rounded,
                      label: 'Profil',
                      selected: currentIndex == 3,
                      onTap: () => onSelect(3),
                    ),
                  ),
                ],
              ),
              // Premium Elevated Center Mic Button
              Positioned(
                top: -32,
                child: Container(
                  key: micKey,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: scaffoldBg,
                  ),
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: palette.micGradient,
                      boxShadow: [
                        BoxShadow(
                          color: palette.micGlow.withOpacity(0.42),
                          blurRadius: 16,
                          spreadRadius: 1,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: onMicPressed,
                        child: const Center(
                          child: Icon(
                            Icons.mic_rounded,
                            color: Colors.white,
                            size: 29,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    super.key,
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final inactive = Theme.of(context).colorScheme.onSurfaceVariant;
    final color = selected ? primary : inactive;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
              decoration: BoxDecoration(
                color: selected ? primary.withOpacity(0.12) : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                selected ? activeIcon : icon,
                color: color,
                size: 23,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: color,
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
