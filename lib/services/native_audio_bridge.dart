import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/meeting_models.dart';
import 'web_speech.dart';

class AudioDeviceInfo {
  const AudioDeviceInfo({
    required this.id,
    required this.name,
    required this.kind,
    this.isVirtualCable = false,
  });

  final String id;
  final String name;
  final String kind; // render | capture
  final bool isVirtualCable;

  factory AudioDeviceInfo.fromMap(Map<Object?, Object?> map) => AudioDeviceInfo(
        id: '${map['id'] ?? ''}',
        name: '${map['name'] ?? ''}',
        kind: '${map['kind'] ?? 'capture'}',
        isVirtualCable: map['isVirtualCable'] == true,
      );
}

class PlatformAudioCapabilities {
  const PlatformAudioCapabilities({
    required this.platformName,
    required this.supportsSystemLoopback,
    required this.supportsAppPlaybackCapture,
    required this.supportsVirtualMicOutput,
    required this.supportsCaptureExclusion,
    required this.hasVirtualCableInstalled,
    required this.speakerphoneCallAdvisory,
  });

  final String platformName;
  final bool supportsSystemLoopback;
  final bool supportsAppPlaybackCapture;
  final bool supportsVirtualMicOutput;
  final bool supportsCaptureExclusion;
  final bool hasVirtualCableInstalled;
  final String speakerphoneCallAdvisory;
}

/// Cầu nối Flutter <-> Native Audio/Window cho Windows (C++ WASAPI/Win32) & Android (Kotlin MediaProjection/TTS).
class NativeAudioBridge {
  static const MethodChannel _method = MethodChannel('com.thongam.app/audio');
  static const EventChannel _chunks = EventChannel('com.thongam.app/audio_chunks');

  Stream<Uint8List>? _audioStream;

  Stream<Uint8List> get audioChunks {
    if (kIsWeb) return const Stream<Uint8List>.empty();
    _audioStream ??= _chunks
        .receiveBroadcastStream()
        .where((event) => event is Uint8List)
        .cast<Uint8List>();
    return _audioStream!;
  }

  Future<PlatformAudioCapabilities> getCapabilities() async {
    if (kIsWeb) {
      return const PlatformAudioCapabilities(
        platformName: 'Web Cloud 24/7',
        supportsSystemLoopback: false,
        supportsAppPlaybackCapture: false,
        supportsVirtualMicOutput: false,
        supportsCaptureExclusion: false,
        hasVirtualCableInstalled: false,
        speakerphoneCallAdvisory:
            'Chạy trực tuyến 24/7 qua HTTPS (không cần khóa API, tắt máy vẫn dùng được): bấm "Bắt đầu nghe" để dịch liên tục hoặc bấm nút Micro để nói Tiếng Việt ra 24 ngôn ngữ.',
      );
    }

    try {
      final raw = await _method.invokeMapMethod<String, dynamic>('getPlatformCapabilities');
      if (raw != null) {
        return PlatformAudioCapabilities(
          platformName: (raw['platformName'] as String?) ?? defaultTargetPlatform.name,
          supportsSystemLoopback: raw['supportsSystemLoopback'] == true,
          supportsAppPlaybackCapture: raw['supportsAppPlaybackCapture'] == true,
          supportsVirtualMicOutput: raw['supportsVirtualMicOutput'] == true,
          supportsCaptureExclusion: raw['supportsCaptureExclusion'] == true,
          hasVirtualCableInstalled: raw['hasVirtualCableInstalled'] == true,
          speakerphoneCallAdvisory: (raw['speakerphoneCallAdvisory'] as String?) ?? '',
        );
      }
    } catch (_) {
      // Fallback an toàn trong môi trường unit test hoặc khi channel chưa gắn
    }

    final isAndroid = defaultTargetPlatform == TargetPlatform.android;
    final isWindows = defaultTargetPlatform == TargetPlatform.windows;
    return PlatformAudioCapabilities(
      platformName: isAndroid ? 'Android' : (isWindows ? 'Windows' : defaultTargetPlatform.name),
      supportsSystemLoopback: isWindows,
      supportsAppPlaybackCapture: isAndroid,
      supportsVirtualMicOutput: isWindows,
      supportsCaptureExclusion: isWindows || isAndroid,
      hasVirtualCableInstalled: false,
      speakerphoneCallAdvisory: isAndroid
          ? 'Trên Android: nghe nội bộ trực tiếp YouTube, X Spaces, Livestream; riêng cuộc gọi WhatsApp/Zoom/Meet/Zalo hãy bật Loa ngoài để dịch 2 chiều.'
          : 'Trên Windows: bắt âm thanh hệ thống trực tiếp từ Zoom, Meet, Teams, Discord, WhatsApp Desktop, YouTube, X Spaces; cài VB-Cable để phát giọng dịch vào cuộc gọi.',
    );
  }

  Future<bool> setExcludeFromCapture(bool exclude) async {
    if (kIsWeb) return false;
    try {
      return await _method.invokeMethod<bool>('setExcludeFromCapture', {'exclude': exclude}) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> setAlwaysOnTop(bool enabled) async {
    if (kIsWeb) return false;
    try {
      return await _method.invokeMethod<bool>('setAlwaysOnTop', {'enabled': enabled}) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> startCapture(AudioCaptureSource source) async {
    if (kIsWeb) return false;
    try {
      return await _method.invokeMethod<bool>('startCapture', {'source': source.key}) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> stopCapture() async {
    if (kIsWeb) return;
    try {
      await _method.invokeMethod<void>('stopCapture');
    } catch (_) {}
  }

  Future<bool> speakNativeTts({required String text, required String locale}) async {
    if (kIsWeb) {
      return webSpeakTts(text, locale);
    }
    try {
      return await _method.invokeMethod<bool>('speakNativeTts', {
            'text': text,
            'locale': locale,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Thu 1 câu nói từ Micro (Tiếng Việt hoặc tiếng đối phương) bằng nhận diện giọng nói trên máy (0 tài khoản).
  Future<String> listenSpeechOnce({required String locale}) async {
    if (kIsWeb) {
      return webListenOnce(locale);
    }
    try {
      return (await _method.invokeMethod<String>('listenSpeechOnce', {'locale': locale}))?.trim() ?? '';
    } catch (_) {
      return '';
    }
  }

  bool startContinuousSpeech({
    required String locale,
    required void Function(String sentence) onSentence,
  }) {
    if (kIsWeb) {
      return webStartContinuous(locale, onSentence);
    }
    return false;
  }

  void stopContinuousSpeech() {
    if (kIsWeb) {
      webStopListening();
    }
  }

  Future<List<AudioDeviceInfo>> listAudioDevices() async {
    if (kIsWeb) return const [];
    try {
      final raw = await _method.invokeListMethod<Map<Object?, Object?>>('listAudioDevices');
      if (raw == null) return const [];
      return raw.map(AudioDeviceInfo.fromMap).toList();
    } catch (_) {
      return const [];
    }
  }
}
