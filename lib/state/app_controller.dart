import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/language_option.dart';
import '../models/meeting_models.dart';
import '../services/ai_provider_engine.dart';
import '../services/local_store.dart';
import '../services/native_audio_bridge.dart';
import '../services/obsidian_exporter.dart';

class ThongAmController extends ChangeNotifier {
  ThongAmController({
    LocalStore? store,
    AiProviderEngine? aiEngine,
    NativeAudioBridge? audioBridge,
  })  : _store = store ?? LocalStore(),
        _ai = aiEngine ?? AiProviderEngine(),
        _bridge = audioBridge ?? NativeAudioBridge();

  final LocalStore _store;
  final AiProviderEngine _ai;
  final NativeAudioBridge _bridge;

  AppSettings settings = const AppSettings();
  List<MeetingSession> sessions = [];
  List<GlossaryTerm> glossary = [];
  List<AudioDeviceInfo> audioDevices = [];
  PlatformAudioCapabilities capabilities = const PlatformAudioCapabilities(
    platformName: 'Đang kiểm tra…',
    supportsSystemLoopback: false,
    supportsAppPlaybackCapture: false,
    supportsVirtualMicOutput: false,
    supportsCaptureExclusion: false,
    hasVirtualCableInstalled: false,
    speakerphoneCallAdvisory: '',
  );

  MeetingSession? activeSession;
  AudioCaptureSource selectedSource = AudioCaptureSource.systemAudio;
  bool isInitialized = false;
  bool isListening = false;
  bool isOverlayCompact = false;
  bool isCheckingConnection = false;
  bool isTranslatingSpeech = false;
  bool isRecordingMic = false;
  bool isGeneratingNotes = false;
  ConnectionCheckResult? lastConnectionCheck;
  String? bannerMessage;
  bool bannerIsError = false;

  StreamSubscription<Uint8List>? _audioSub;
  int _entryCounter = 0;

  Future<void> initialize() async {
    settings = await _store.loadSettings();
    sessions = await _store.loadSessions();
    glossary = await _store.loadGlossary();
    capabilities = await _bridge.getCapabilities();
    audioDevices = await _bridge.listAudioDevices();

    if (capabilities.supportsAppPlaybackCapture && !capabilities.supportsSystemLoopback) {
      selectedSource = AudioCaptureSource.speakerphoneCall;
    } else {
      selectedSource = AudioCaptureSource.systemAudio;
    }

    if (capabilities.supportsCaptureExclusion) {
      await _bridge.setExcludeFromCapture(settings.excludeFromScreenShare);
    }

    isInitialized = true;
    notifyListeners();
  }

  void setCaptureSource(AudioCaptureSource source) {
    selectedSource = source;
    notifyListeners();
  }

  void toggleOverlayCompact() {
    isOverlayCompact = !isOverlayCompact;
    notifyListeners();
  }

  void clearBanner() {
    bannerMessage = null;
    bannerIsError = false;
    notifyListeners();
  }

  void _showNotice(String message, {bool isError = false}) {
    bannerMessage = message;
    bannerIsError = isError;
    notifyListeners();
  }

  Future<void> updateSettings(AppSettings updated) async {
    settings = updated;
    notifyListeners();
    await _store.saveSettings(updated);
    if (capabilities.supportsCaptureExclusion) {
      await _bridge.setExcludeFromCapture(updated.excludeFromScreenShare);
    }
    if (capabilities.supportsSystemLoopback) {
      await _bridge.setAlwaysOnTop(updated.alwaysOnTop);
    }
  }

  Future<void> setSpeakTargetLanguage(String code) async {
    await updateSettings(settings.copyWith(speakTargetLanguage: code));
  }

  Future<void> setMyLanguage(String code) async {
    await updateSettings(
      settings.copyWith(
        myLanguage: code,
        listenTargetLanguage: code,
      ),
    );
  }

  Future<void> swapSpeakLanguages() async {
    final prevMine = settings.myLanguage;
    final prevTarget = settings.speakTargetLanguage;
    await updateSettings(
      settings.copyWith(
        myLanguage: prevTarget,
        speakTargetLanguage: prevMine,
      ),
    );
  }

  Future<void> testAiConnection() async {
    isCheckingConnection = true;
    notifyListeners();
    lastConnectionCheck = await _ai.testConnection(settings.activeAiConfig());
    isCheckingConnection = false;
    _showNotice(lastConnectionCheck!.message, isError: !lastConnectionCheck!.ok);
  }

  Future<void> refreshAudioDevices() async {
    capabilities = await _bridge.getCapabilities();
    audioDevices = await _bridge.listAudioDevices();
    notifyListeners();
  }

  Future<void> startListening({String platformHint = 'Zoom / Meet / WhatsApp / Livestream'}) async {
    if (isListening) return;
    final now = DateTime.now();
    activeSession = MeetingSession(
      id: 'ta-${now.millisecondsSinceEpoch}',
      title: 'Phiên họp ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')} (${now.day}/${now.month})',
      startedAt: now,
      captureSource: selectedSource,
      platformHint: platformHint,
    );
    isListening = true;
    clearBanner();

    final nativeStarted = await _bridge.startCapture(selectedSource);
    _audioSub?.cancel();
    if (nativeStarted) {
      _audioSub = _bridge.audioChunks.listen(_handleIncomingAudioChunk);
      _showNotice('Đang lắng nghe (${selectedSource.title}). Mọi câu nói sẽ được dịch tự động.');
    } else {
      final callerLang = LanguageCatalog.byCode(settings.speakTargetLanguage);
      final webContStarted = _bridge.startContinuousSpeech(
        locale: callerLang.ttsLocale,
        onSentence: _handleContinuousRecognizedSentence,
      );
      if (webContStarted) {
        _showNotice(
          'Đang nghe liên tục tiếng ${callerLang.vietnameseName} qua Micro và tự dịch sang Tiếng Việt 24/7.',
        );
      } else {
        _showNotice(
          'Đã bật phiên dịch 24/7. Bấm nút Micro hoặc gõ Tiếng Việt bên dưới để dịch và phát ra ${callerLang.vietnameseName}.',
        );
      }
    }
    notifyListeners();
  }

  Future<void> _handleContinuousRecognizedSentence(String sentence) async {
    if (!isListening || activeSession == null || sentence.trim().isEmpty) return;
    final callerLang = LanguageCatalog.byCode(settings.speakTargetLanguage);
    final myLang = LanguageCatalog.byCode(settings.listenTargetLanguage);
    String translated = '';
    try {
      translated = await _ai.translateSpokenText(
        text: sentence,
        config: settings.activeAiConfig(),
        sourceLangCode: callerLang.code,
        targetLangCode: myLang.code,
        glossary: glossary,
      );
    } catch (_) {
      translated = '';
    }
    if (activeSession == null) return;
    final elapsed = DateTime.now().difference(activeSession!.startedAt).inMilliseconds / 1000.0;
    final entry = TranscriptEntry(
      id: 'cont-${++_entryCounter}',
      timestampSec: elapsed,
      direction: SpeechDirection.incoming,
      speakerLabel: 'Người gọi (${callerLang.vietnameseName})',
      srcLang: callerLang.code,
      dstLang: myLang.code,
      srcText: sentence,
      dstText: translated,
      sourcePlatform: 'Trực tiếp 24/7',
    );
    activeSession = activeSession!.copyWith(entries: [...activeSession!.entries, entry]);
    notifyListeners();
  }

  Future<void> stopListening() async {
    if (!isListening) return;
    isListening = false;
    _bridge.stopContinuousSpeech();
    await _audioSub?.cancel();
    _audioSub = null;
    await _bridge.stopCapture();

    if (activeSession != null && activeSession!.entries.isNotEmpty) {
      var finished = activeSession!.copyWith(endedAt: DateTime.now());
      if (settings.activeAiConfig().isConfigured && finished.notes.isEmpty) {
        try {
          isGeneratingNotes = true;
          notifyListeners();
          final notes = await _ai.generateMeetingNotes(
            entries: finished.entries,
            config: settings.activeAiConfig(),
            notesLangCode: settings.notesLanguage,
            isFinal: true,
          );
          finished = finished.copyWith(
            title: notes.title.trim().isNotEmpty ? notes.title.trim() : finished.title,
            notes: notes,
          );
        } catch (_) {
          // Vẫn lưu nguyên văn bản ghi song ngữ ngay cả khi gọi biên bản thất bại
        } finally {
          isGeneratingNotes = false;
        }
      }

      sessions = [finished, ...sessions.where((s) => s.id != finished.id)];
      await _store.saveSessions(sessions);

      if (settings.autoExportObsidian && settings.obsidianFolderPath.trim().isNotEmpty) {
        try {
          final savedPath = await ObsidianExporter.saveToFolder(
            finished,
            settings.obsidianFolderPath.trim(),
          );
          _showNotice('Đã kết thúc và tự lưu biên bản vào Obsidian: $savedPath');
        } catch (e) {
          _showNotice('Đã lưu trong ứng dụng nhưng chưa ghi được vào thư mục Obsidian: $e', isError: true);
        }
      } else {
        _showNotice('Đã lưu phiên họp vào Kho biên bản (${finished.entries.length} câu thoại).');
      }
      activeSession = finished;
    } else {
      activeSession = null;
      _showNotice('Đã dừng lắng nghe.');
    }
    notifyListeners();
  }

  Future<void> _handleIncomingAudioChunk(Uint8List wavBytes) async {
    final session = activeSession;
    if (session == null || !isListening) return;
    final config = settings.activeAiConfig();
    if (!config.isConfigured) {
      _showNotice('Chưa cấu hình khóa AI — vào Cài đặt để dán khóa Gemini / OpenRouter / OpenAI / Ling.', isError: true);
      return;
    }
    try {
      final heard = await _ai.hearAndTranslateAudio(
        wavBytes: wavBytes,
        config: config,
        targetLangCode: settings.listenTargetLanguage,
        glossary: glossary,
      );
      if (heard == null || activeSession == null) return;
      final elapsed = DateTime.now().difference(activeSession!.startedAt).inMilliseconds / 1000.0;
      final langLabel = LanguageCatalog.byCode(heard.detectedLang).vietnameseName;
      final entry = TranscriptEntry(
        id: 'in-${++_entryCounter}',
        timestampSec: elapsed,
        direction: SpeechDirection.incoming,
        speakerLabel: 'Đối phương ($langLabel)',
        srcLang: heard.detectedLang,
        dstLang: settings.listenTargetLanguage,
        srcText: heard.originalText,
        dstText: heard.translatedText,
        sourcePlatform: activeSession!.platformHint,
      );
      activeSession = activeSession!.copyWith(entries: [...activeSession!.entries, entry]);
      notifyListeners();
    } catch (e) {
      _showNotice('Tạm gián đoạn dịch đoạn âm thanh vừa rồi: $e', isError: true);
    }
  }

  /// Luồng trọng tâm: Nói/nhập Tiếng Việt -> dịch sang ngôn ngữ đích tùy chọn (24 ngôn ngữ) -> đọc ra TTS.
  Future<void> speakToTargetLanguage(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty) return;

    if (activeSession == null) {
      await startListening();
    }
    isTranslatingSpeech = true;
    notifyListeners();

    final srcLang = LanguageCatalog.byCode(settings.myLanguage);
    final dstLang = LanguageCatalog.byCode(settings.speakTargetLanguage);
    final config = settings.activeAiConfig();

    String translated;
    try {
      if (config.isConfigured) {
        translated = await _ai.translateSpokenText(
          text: text,
          config: config,
          sourceLangCode: srcLang.code,
          targetLangCode: dstLang.code,
          glossary: glossary,
        );
      } else {
        translated = '[Chế độ thử chưa gắn khóa AI → ${dstLang.vietnameseName}] $text';
      }
    } catch (e) {
      isTranslatingSpeech = false;
      _showNotice('Không dịch được câu vừa nói (tuyệt đối không phát nguyên văn chưa dịch): $e', isError: true);
      return;
    }

    final elapsed = DateTime.now().difference(activeSession!.startedAt).inMilliseconds / 1000.0;
    final entry = TranscriptEntry(
      id: 'out-${++_entryCounter}',
      timestampSec: elapsed,
      direction: SpeechDirection.outgoing,
      speakerLabel: 'Tôi (${srcLang.vietnameseName} → ${dstLang.vietnameseName})',
      srcLang: srcLang.code,
      dstLang: dstLang.code,
      srcText: text,
      dstText: translated,
      sourcePlatform: activeSession!.platformHint,
    );
    activeSession = activeSession!.copyWith(entries: [...activeSession!.entries, entry]);
    isTranslatingSpeech = false;
    notifyListeners();

    if (settings.autoSpeakTranslation && config.isConfigured) {
      await replayEntryVoice(entry);
    }
  }

  Future<void> replayEntryVoice(TranscriptEntry entry) async {
    final textToRead = entry.dstText.trim().isNotEmpty ? entry.dstText.trim() : entry.srcText.trim();
    if (textToRead.isEmpty) return;
    final locale = LanguageCatalog.byCode(entry.dstLang).ttsLocale;
    final spoke = await _bridge.speakNativeTts(text: textToRead, locale: locale);
    if (!spoke) {
      _showNotice('Đã sẵn sàng câu dịch (${LanguageCatalog.byCode(entry.dstLang).vietnameseName}). Trên Android/Windows sẽ tự động đọc ra loa / micro ảo.');
    }
  }

  /// Thu giọng nói Tiếng Việt trực tiếp từ Micro -> dịch qua Ollama/AI -> phát ra ngôn ngữ đối phương.
  Future<void> recordMyVoiceAndSpeak() async {
    if (isRecordingMic || isTranslatingSpeech) return;
    isRecordingMic = true;
    final myLang = LanguageCatalog.byCode(settings.myLanguage);
    _showNotice('Đang nghe Micro (${myLang.vietnameseName})… Hãy nói câu của bạn.');
    final recognized = await _bridge.listenSpeechOnce(locale: myLang.ttsLocale);
    isRecordingMic = false;
    notifyListeners();

    if (recognized.isEmpty) {
      _showNotice('Chưa nghe rõ câu nói từ Micro. Hãy kiểm tra quyền Micro hoặc nói gần hơn.', isError: true);
      return;
    }
    await speakToTargetLanguage(recognized);
  }

  /// Thu giọng người gọi nước ngoài từ Loa ngoài / Micro -> dịch sang Tiếng Việt qua Ollama/AI.
  Future<void> recordCallerVoiceAndTranslate() async {
    if (isRecordingMic) return;
    if (activeSession == null) {
      await startListening(platformHint: 'Cuộc gọi Loa ngoài / Micro');
    }
    isRecordingMic = true;
    final callerLang = LanguageCatalog.byCode(settings.speakTargetLanguage);
    final myLang = LanguageCatalog.byCode(settings.listenTargetLanguage);
    _showNotice('Đang nghe tiếng đối phương (${callerLang.vietnameseName}) qua Micro…');
    final recognized = await _bridge.listenSpeechOnce(locale: callerLang.ttsLocale);
    isRecordingMic = false;
    notifyListeners();

    if (recognized.isEmpty) {
      _showNotice('Chưa bắt được câu nói của đối phương. Khi gọi trên điện thoại, hãy bật Loa ngoài.', isError: true);
      return;
    }

    String translated = '';
    try {
      translated = await _ai.translateSpokenText(
        text: recognized,
        config: settings.activeAiConfig(),
        sourceLangCode: callerLang.code,
        targetLangCode: myLang.code,
        glossary: glossary,
      );
    } catch (e) {
      _showNotice('Nghe được "$recognized" nhưng chưa kết nối được AI để dịch: $e', isError: true);
      translated = '';
    }

    final elapsed = DateTime.now().difference(activeSession!.startedAt).inMilliseconds / 1000.0;
    final entry = TranscriptEntry(
      id: 'mic-in-${++_entryCounter}',
      timestampSec: elapsed,
      direction: SpeechDirection.incoming,
      speakerLabel: 'Người gọi (${callerLang.vietnameseName})',
      srcLang: callerLang.code,
      dstLang: myLang.code,
      srcText: recognized,
      dstText: translated,
      sourcePlatform: 'Loa ngoài / Micro',
    );
    activeSession = activeSession!.copyWith(entries: [...activeSession!.entries, entry]);
    clearBanner();
    notifyListeners();
  }

  /// Chạy mẫu mô phỏng 1 câu đối tác nước ngoài gọi tới để người dùng kiểm tra giao diện & luồng ngay.
  Future<void> simulateForeignCallerSample() async {
    if (activeSession == null) {
      await startListening(platformHint: 'Zoom / WhatsApp (Mẫu)');
    }
    final target = LanguageCatalog.byCode(settings.speakTargetLanguage);
    final sampleByCode = <String, (String, String)>{
      'en': (
        'Could you confirm the shipping schedule and pricing for our Q1 order?',
        'Bạn có thể xác nhận lịch giao hàng và báo giá cho đơn hàng Quý 1 được không?'
      ),
      'zh-CN': (
        '请问这批货下周三之前能送到胡志明市吗？',
        'Xin hỏi lô hàng này có thể giao tới TP.HCM trước thứ Tư tuần sau không?'
      ),
      'ja': (
        '来週の月曜日にオンラインで最終仕様を確認できますか？',
        'Thứ Hai tuần sau chúng ta có thể họp trực tuyến chốt thông số cuối cùng không?'
      ),
      'ko': (
        '이번 프로젝트 일정과 예상 비용을 공유해 주실 수 있나요?',
        'Bạn có thể chia sẻ tiến độ dự án này và chi phí dự kiến được không?'
      ),
      'fr': (
        'Pouvons-nous organiser une démonstration produit demain matin ?',
        'Chúng ta có thể tổ chức buổi trình diễn sản phẩm vào sáng mai không?'
      ),
      'de': (
        'Können Sie uns bitte das aktualisierte Angebot per E-Mail senden?',
        'Bạn vui lòng gửi cho chúng tôi bảng báo giá cập nhật qua email nhé?'
      ),
      'es': (
        '¿Cuál es el tiempo estimado de entrega para este pedido?',
        'Thời gian giao hàng dự kiến cho đơn hàng này là bao lâu?'
      ),
      'ru': (
        'Можем ли мы обсудить условия сотрудничества сегодня вечером?',
        'Chúng ta có thể thảo luận điều khoản hợp tác vào tối nay không?'
      ),
      'th': (
        'ช่วยยืนยันเวลาการประชุมและรายละเอียดสัญญาให้หน่อยได้ไหมครับ',
        'Bạn giúp xác nhận thời gian họp và chi tiết hợp đồng được không?'
      ),
    };

    final pair = sampleByCode[target.code] ?? sampleByCode['en']!;
    final elapsed = DateTime.now().difference(activeSession!.startedAt).inMilliseconds / 1000.0;
    final entry = TranscriptEntry(
      id: 'sim-${++_entryCounter}',
      timestampSec: elapsed,
      direction: SpeechDirection.incoming,
      speakerLabel: 'Người gọi (${target.vietnameseName})',
      srcLang: target.code,
      dstLang: settings.listenTargetLanguage,
      srcText: pair.$1,
      dstText: pair.$2,
      sourcePlatform: 'Mẫu trực tiếp',
    );
    activeSession = activeSession!.copyWith(entries: [...activeSession!.entries, entry]);
    notifyListeners();
  }

  Future<void> generateActiveNotes() async {
    final session = activeSession;
    if (session == null || session.entries.isEmpty) {
      _showNotice('Chưa có câu thoại nào để tổng hợp biên bản.', isError: true);
      return;
    }
    final config = settings.activeAiConfig();
    if (!config.isConfigured) {
      // Tạo biên bản mẫu cục bộ để người dùng vẫn thấy cấu trúc rõ ràng khi chưa có khóa
      final localSummary = 'Phiên gồm ${session.entries.length} lượt thoại qua ${session.captureSource.title} '
          '(${session.languages.join(", ")}). Gắn khóa AI trong Cài đặt để AI tóm tắt chuyên sâu.';
      activeSession = session.copyWith(
        notes: MeetingNotes(
          title: session.title,
          summary: localSummary,
          topics: ['Trao đổi song ngữ trực tiếp (${session.languages.join(" / ")})'],
          conclusions: ['Đã ghi nhận đầy đủ ${session.entries.length} lượt đối thoại.'],
          isFinal: false,
        ),
      );
      _showNotice('Đã tạo khung biên bản nhanh (gắn khóa AI để tóm tắt chi tiết tự động).');
      return;
    }

    isGeneratingNotes = true;
    notifyListeners();
    try {
      final notes = await _ai.generateMeetingNotes(
        entries: session.entries,
        config: config,
        notesLangCode: settings.notesLanguage,
        isFinal: !isListening,
      );
      activeSession = session.copyWith(
        title: notes.title.trim().isNotEmpty ? notes.title.trim() : session.title,
        notes: notes,
      );
      _showNotice('Đã cập nhật biên bản họp AI.');
    } catch (e) {
      _showNotice('Không tạo được biên bản AI: $e', isError: true);
    } finally {
      isGeneratingNotes = false;
      notifyListeners();
    }
  }

  Future<String?> exportSessionToObsidian(MeetingSession session) async {
    final folder = settings.obsidianFolderPath.trim();
    if (folder.isEmpty) {
      _showNotice('Hãy chọn đường dẫn thư mục Obsidian Vault trong mục Cài đặt trước khi lưu.', isError: true);
      return null;
    }
    try {
      final path = await ObsidianExporter.saveToFolder(session, folder);
      _showNotice('Đã xuất biên bản chuẩn Obsidian tại: $path');
      return path;
    } catch (e) {
      _showNotice('Không ghi được file vào thư mục Obsidian: $e', isError: true);
      return null;
    }
  }

  Future<void> addGlossaryTerm(GlossaryTerm term) async {
    if (term.canonical.trim().isEmpty) return;
    glossary = [term, ...glossary.where((g) => g.canonical.toLowerCase() != term.canonical.toLowerCase())];
    notifyListeners();
    await _store.saveGlossary(glossary);
  }

  Future<void> removeGlossaryTerm(String canonical) async {
    glossary = glossary.where((g) => g.canonical != canonical).toList();
    notifyListeners();
    await _store.saveGlossary(glossary);
  }

  Future<void> deleteSession(String id) async {
    sessions = sessions.where((s) => s.id != id).toList();
    notifyListeners();
    await _store.saveSessions(sessions);
  }

  @override
  void dispose() {
    _audioSub?.cancel();
    super.dispose();
  }
}
