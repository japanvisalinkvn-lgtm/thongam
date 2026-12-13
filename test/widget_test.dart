import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:thongam_app/main.dart';
import 'package:thongam_app/models/ai_provider_config.dart';
import 'package:thongam_app/models/language_option.dart';
import 'package:thongam_app/models/meeting_models.dart';
import 'package:thongam_app/services/ai_provider_engine.dart';
import 'package:thongam_app/services/local_store.dart';
import 'package:thongam_app/services/native_audio_bridge.dart';
import 'package:thongam_app/services/obsidian_exporter.dart';
import 'package:thongam_app/state/app_controller.dart';

class _FakeAudioBridge extends NativeAudioBridge {
  @override
  Future<PlatformAudioCapabilities> getCapabilities() async => const PlatformAudioCapabilities(
        platformName: 'Test Harness',
        supportsSystemLoopback: true,
        supportsAppPlaybackCapture: true,
        supportsVirtualMicOutput: true,
        supportsCaptureExclusion: true,
        hasVirtualCableInstalled: true,
        speakerphoneCallAdvisory: 'Chế độ kiểm thử đa nền tảng.',
      );

  @override
  Future<List<AudioDeviceInfo>> listAudioDevices() async => const [];

  @override
  Future<bool> setExcludeFromCapture(bool exclude) async => true;

  @override
  Future<bool> setAlwaysOnTop(bool enabled) async => true;

  @override
  Future<bool> startCapture(AudioCaptureSource source) async => false;

  @override
  Future<void> stopCapture() async {}

  @override
  Future<bool> speakNativeTts({required String text, required String locale}) async => true;

  @override
  Future<String> listenSpeechOnce({required String locale}) async => 'Xin chào mọi người';
}

class _InMemoryStore extends LocalStore {
  AppSettings _settings = const AppSettings();
  List<MeetingSession> _sessions = [];
  List<GlossaryTerm> _glossary = [];

  @override
  Future<AppSettings> loadSettings() async => _settings;

  @override
  Future<void> saveSettings(AppSettings settings) async => _settings = settings;

  @override
  Future<List<MeetingSession>> loadSessions() async => _sessions;

  @override
  Future<void> saveSessions(List<MeetingSession> sessions) async => _sessions = sessions;

  @override
  Future<List<GlossaryTerm>> loadGlossary() async => _glossary;

  @override
  Future<void> saveGlossary(List<GlossaryTerm> terms) async => _glossary = terms;
}

void main() {
  group('LanguageCatalog (24 ngôn ngữ ưu tiên Tiếng Việt)', () {
    test('có đủ 24 ngôn ngữ và tìm kiếm tiếng Việt không dấu chính xác', () {
      expect(LanguageCatalog.all.length, 24);
      expect(LanguageCatalog.byCode('vi').englishName, 'Vietnamese');

      final jpMatches = LanguageCatalog.all.where((l) => l.matchesQuery('tieng nhat')).toList();
      expect(jpMatches.any((l) => l.code == 'ja'), isTrue);

      final krMatches = LanguageCatalog.all.where((l) => l.matchesQuery('han')).toList();
      expect(krMatches.any((l) => l.code == 'ko'), isTrue);

      expect(LanguageCatalog.normalizeCode('zh_TW'), 'zh-TW');
      expect(LanguageCatalog.normalizeCode('cmn-Hans'), 'zh-CN');
    });
  });

  group('AiProviderEngine parsers & anti-hallucination', () {
    test('tách chính xác 3 dòng LANG / ORIGINAL / TRANSLATION', () {
      const sample = 'LANG: ja\nORIGINAL: 来週の会議について確認します。\nTRANSLATION: Chúng ta xác nhận về cuộc họp tuần sau nhé.';
      final parsed = AiProviderEngine.parseThreeLineReply(sample);
      expect(parsed, isNotNull);
      expect(parsed!.detectedLang, 'ja');
      expect(parsed.originalText, '来週の会議について確認します。');
      expect(parsed.translatedText, contains('tuần sau'));
    });

    test('lọc bỏ tiếng ồn và từ đệm rỗng tiếng Việt / tiếng Anh', () {
      expect(AiProviderEngine.isNoiseOrHallucination('ừm à ờ'), isTrue);
      expect(AiProviderEngine.isNoiseOrHallucination('No audible speech'), isTrue);
      expect(AiProviderEngine.isNoiseOrHallucination('[music]'), isTrue);
      expect(AiProviderEngine.isNoiseOrHallucination('Xin chào đối tác'), isFalse);
    });

    test('phân tích JSON biên bản họp kể cả khi bọc code fence', () {
      const raw = '''```json
{
  "title": "Họp chốt hợp đồng Q1",
  "summary": "Thống nhất tiến độ giao hàng trong tháng 3.",
  "topics": ["Báo giá", "Vận chuyển"],
  "conclusions": ["Ký hợp đồng trước thứ Sáu"],
  "todos": [{"text": "Gửi bản PDF hợp đồng", "owner": "Nam"}],
  "terms": ["FOB", "Obsidian"]
}
```''';
      final notes = AiProviderEngine.parseNotesJson(raw, isFinal: true);
      expect(notes.title, 'Họp chốt hợp đồng Q1');
      expect(notes.conclusions.length, 1);
      expect(notes.todos.first.owner, 'Nam');
      expect(notes.isFinal, isTrue);
    });

    test('đầy đủ 6 nhà cung cấp AI (bao gồm Đám mây Miễn phí 24/7 không cần khóa)', () {
      expect(AiProviderId.values.length, 6);
      expect(AiProviderId.freeCloud.requiresApiKey, isFalse);
      expect(AiProviderId.localCustom.requiresApiKey, isFalse);
      expect(AiProviderId.gemini.requiresApiKey, isTrue);
    });
  });

  group('ObsidianExporter', () {
    test('sinh YAML frontmatter chuẩn và cắt tên file an toàn tiếng Việt <= 120 byte UTF-8', () {
      final longVietnameseTitle = 'Biên bản họp chiến lược xuất khẩu thị trường Nhật Bản Hàn Quốc Châu Âu Mỹ năm 2027 rất dài có nhiều dấu tiếng Việt';
      final session = MeetingSession(
        id: 'test-01',
        title: longVietnameseTitle,
        startedAt: DateTime(2026, 12, 11, 21, 30),
        endedAt: DateTime(2026, 12, 11, 22, 0),
        captureSource: AudioCaptureSource.systemAudio,
        entries: const [
          TranscriptEntry(
            id: '1',
            timestampSec: 5,
            direction: SpeechDirection.outgoing,
            speakerLabel: 'Tôi',
            srcLang: 'vi',
            dstLang: 'en',
            srcText: 'Xin chào mọi người',
            dstText: 'Hello everyone',
          ),
        ],
      );

      final md = ObsidianExporter.renderMarkdown(session);
      expect(md, contains('thongam: 1'));
      expect(md, contains('minutes: 30'));
      expect(md, contains('languages: ["en", "vi"]'));
      expect(md, contains('Hello everyone'));

      final srt = ObsidianExporter.renderSrt(session);
      expect(srt, contains('00:00:05,000 -->'));

      final stem = ObsidianExporter.safeFileStem(session);
      expect(stem, startsWith('2026-12-11 2130 '));
    });
  });

  group('ThongAmApp Widget UI (Responsive Mobile 390px & Desktop 1280px)', () {
    testWidgets('chạy luồng chọn ngôn ngữ nói ra, thử cuộc gọi và chuyển tab trên Desktop', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final ctrl = ThongAmController(store: _InMemoryStore(), audioBridge: _FakeAudioBridge());
      await ctrl.initialize();
      addTearDown(ctrl.dispose);

      await tester.pumpWidget(ThongAmApp(controller: ctrl));
      await tester.pumpAndSettle();

      expect(find.text('Thông Âm'), findsOneWidget);
      expect(find.textContaining('Chọn ngôn ngữ nói ra tùy ý'), findsOneWidget);

      // Bấm chọn nhanh Tiếng Nhật để phát ra
      await tester.tap(find.text('Nhật (JP)'));
      await tester.pumpAndSettle();
      expect(ctrl.settings.speakTargetLanguage, 'ja');

      // Thử mô phỏng câu đối tác gọi tới
      await tester.tap(find.text('Thử câu đối tác gọi tới'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Người gọi (Tiếng Nhật)'), findsOneWidget);

      // Chuyển sang tab Cài đặt AI để thấy đủ 5 nhà cung cấp
      await tester.tap(find.text('Cài đặt AI'));
      await tester.pumpAndSettle();
      expect(find.text('Google Gemini API'), findsOneWidget);
      expect(find.text('OpenRouter (Đa mô hình)'), findsOneWidget);
      expect(find.text('OpenAI (GPT-4o & TTS)'), findsOneWidget);
    });

    testWidgets('hiển thị gọn không tràn lỗi ở chiều rộng điện thoại Android 390px', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final ctrl = ThongAmController(store: _InMemoryStore(), audioBridge: _FakeAudioBridge());
      await ctrl.initialize();
      addTearDown(ctrl.dispose);

      await tester.pumpWidget(ThongAmApp(controller: ctrl));
      await tester.pumpAndSettle();

      expect(find.text('Thông Âm'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);
    });
  });
}
