import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

enum VoiceStatus {
  idle,
  initializing,
  listening,
  unavailable,
  permissionDenied,
  offlineLanguageMissing,
  error,
}

class IndonesianVoiceSupport {
  final bool isAvailable;
  final bool isOnDeviceApiSupported;
  final bool isIndonesianInstalled;
  final bool isIndonesianSupported;
  final bool isIndonesianPending;
  final List<String> installedLocales;
  final List<String> supportedLocales;
  final String message;

  const IndonesianVoiceSupport({
    required this.isAvailable,
    required this.isOnDeviceApiSupported,
    required this.isIndonesianInstalled,
    required this.isIndonesianSupported,
    required this.isIndonesianPending,
    required this.installedLocales,
    required this.supportedLocales,
    required this.message,
  });

  bool get needsDownload =>
      isAvailable &&
      isOnDeviceApiSupported &&
      isIndonesianSupported &&
      !isIndonesianInstalled &&
      !isIndonesianPending;

  factory IndonesianVoiceSupport.fromMap(Map<dynamic, dynamic> map) {
    return IndonesianVoiceSupport(
      isAvailable: map['isAvailable'] as bool? ?? false,
      isOnDeviceApiSupported: map['isOnDeviceApiSupported'] as bool? ?? false,
      isIndonesianInstalled: map['isIndonesianInstalled'] as bool? ?? false,
      isIndonesianSupported: map['isIndonesianSupported'] as bool? ?? false,
      isIndonesianPending: map['isIndonesianPending'] as bool? ?? false,
      installedLocales: (map['installedLocales'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      supportedLocales: (map['supportedLocales'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      message: map['message'] as String? ?? '',
    );
  }
}

class VoiceService extends ChangeNotifier {
  final SpeechToText _speech = SpeechToText();

  VoiceStatus _status = VoiceStatus.idle;
  String _recognizedText = '';
  String _errorMessage = '';
  String _selectedLocaleId = 'id-ID';
  bool _hasIndonesianLocale = false;
  bool _initialized = false;
  List<String> _availableLocales = [];
  IndonesianVoiceSupport? _voiceSupport;
  bool _isCheckingSupport = false;

  VoiceStatus get status => _status;
  String get recognizedText => _recognizedText;
  String get errorMessage => _errorMessage;
  String get selectedLocaleId => _selectedLocaleId;
  bool get hasIndonesianLocale => _hasIndonesianLocale;
  List<String> get availableLocales => _availableLocales;
  IndonesianVoiceSupport? get voiceSupport => _voiceSupport;
  bool get isCheckingSupport => _isCheckingSupport;
  bool get isListening => _status == VoiceStatus.listening;

  Future<bool> _ensurePermission() async {
    final status = await Permission.microphone.status;
    if (status.isGranted) return true;
    final result = await Permission.microphone.request();
    return result.isGranted;
  }

  Future<void> startListening({
    required void Function(String text) onResult,
  }) async {
    _errorMessage = '';
    _status = VoiceStatus.initializing;
    notifyListeners();

    final hasPermission = await _ensurePermission();
    if (!hasPermission) {
      _status = VoiceStatus.permissionDenied;
      _errorMessage =
          'Izin mikrofon ditolak. Aktifkan izin mikrofon di Pengaturan aplikasi.';
      notifyListeners();
      return;
    }

    if (!_initialized) {
      final available = await _speech.initialize(
        onStatus: _onSpeechStatus,
        onError: _onSpeechError,
      );
      if (!available) {
        _status = VoiceStatus.unavailable;
        _errorMessage =
            'Layanan pengenalan suara tidak tersedia di perangkat ini.';
        notifyListeners();
        return;
      }

      try {
        final locales = await _speech
            .locales()
            .timeout(const Duration(seconds: 2), onTimeout: () => []);
        _availableLocales = locales.map((l) => l.localeId).toList();
        final idLocale = locales.where((loc) {
          final id = loc.localeId.toLowerCase();
          return id == 'id-id' ||
              id == 'id_id' ||
              id == 'in-id' ||
              id == 'in_id' ||
              id.startsWith('id-') ||
              id.startsWith('id_');
        }).toList();

        if (idLocale.isNotEmpty) {
          // Android RecognizerIntent.EXTRA_LANGUAGE uses BCP-47 hyphen format (id-ID).
          _selectedLocaleId = 'id-ID';
          _hasIndonesianLocale = true;
        } else {
          // Still force BCP-47 id-ID even if Android 13+ on-device list doesn't include it.
          _selectedLocaleId = 'id-ID';
          _hasIndonesianLocale = false;
        }
      } catch (_) {
        _selectedLocaleId = 'id-ID';
        _hasIndonesianLocale = false;
      }
      _initialized = true;
    }

    _recognizedText = '';
    _status = VoiceStatus.listening;
    notifyListeners();

    await _speech.listen(
      localeId: _selectedLocaleId,
      listenFor: const Duration(seconds: 20),
      pauseFor: const Duration(seconds: 3),
      listenOptions: SpeechListenOptions(
        partialResults: true,
        cancelOnError: true,
      ),
      onResult: (SpeechRecognitionResult result) {
        _recognizedText = result.recognizedWords;
        onResult(_recognizedText);
        if (result.finalResult) {
          _status = VoiceStatus.idle;
        }
        notifyListeners();
      },
    );
  }

  Future<void> stopListening() async {
    await _speech.stop();
    if (_status == VoiceStatus.listening) {
      _status = VoiceStatus.idle;
      notifyListeners();
    }
  }

  void resetState() {
    _status = VoiceStatus.idle;
    _errorMessage = '';
    notifyListeners();
  }

  void _onSpeechStatus(String status) {
    if (status == 'done' || status == 'notListening') {
      if (_status == VoiceStatus.listening) {
        _status = VoiceStatus.idle;
        notifyListeners();
      }
    }
  }

  void _onSpeechError(SpeechRecognitionError error) {
    final msg = error.errorMsg.toLowerCase();
    // Network / offline language pack missing errors from Android SpeechRecognizer
    if (msg.contains('network') ||
        msg.contains('language') ||
        msg.contains('offline') ||
        msg.contains('error_client') ||
        msg.contains('server')) {
      _status = VoiceStatus.offlineLanguageMissing;
      _errorMessage =
          'Koneksi internet tidak tersedia atau paket bahasa offline Indonesia (id_ID) belum terunduh.';
    } else if (msg.contains('no_match') || msg.contains('speech_timeout')) {
      _status = VoiceStatus.error;
      _errorMessage = 'Suara tidak terdengar jelas. Silakan coba lagi atau gunakan mode ketik.';
    } else {
      _status = VoiceStatus.error;
      _errorMessage = 'Gagal mengenali suara (${error.errorMsg}).';
    }
    notifyListeners();
  }

  static const MethodChannel _settingsChannel =
      MethodChannel('com.kasku.app/settings');

  Future<IndonesianVoiceSupport?> checkIndonesianVoiceSupport({
    bool requestPermission = false,
  }) async {
    if (!Platform.isAndroid) return null;
    if (requestPermission) {
      await _ensurePermission();
    }

    _isCheckingSupport = true;
    notifyListeners();
    try {
      final result = await _settingsChannel
          .invokeMapMethod<String, dynamic>('checkIndonesianVoiceSupport');
      if (result != null) {
        _voiceSupport = IndonesianVoiceSupport.fromMap(result);
        if (_voiceSupport!.isIndonesianInstalled) {
          _hasIndonesianLocale = true;
          _selectedLocaleId = 'id-ID';
        }
      }
    } catch (e) {
      _voiceSupport = IndonesianVoiceSupport(
        isAvailable: false,
        isOnDeviceApiSupported: false,
        isIndonesianInstalled: false,
        isIndonesianSupported: false,
        isIndonesianPending: false,
        installedLocales: const [],
        supportedLocales: const [],
        message: 'Gagal memeriksa dukungan suara perangkat: $e',
      );
    } finally {
      _isCheckingSupport = false;
      notifyListeners();
    }
    return _voiceSupport;
  }

  Future<bool> downloadIndonesianVoiceModel() async {
    if (!Platform.isAndroid) return false;
    try {
      final triggered = await _settingsChannel
          .invokeMethod<bool>('downloadIndonesianVoiceModel');
      if (triggered == true) {
        // Re-check after triggering download
        Future.delayed(const Duration(seconds: 2), () {
          checkIndonesianVoiceSupport();
        });
        return true;
      }
    } catch (_) {
      // Fallback handled below
    }
    return false;
  }

  Future<void> openOfflineSpeechSettings() async {
    if (!Platform.isAndroid) return;
    try {
      await _settingsChannel.invokeMethod('openVoiceSettings');
    } catch (_) {
      // Ignore if platform channel fails
    }
  }
}
