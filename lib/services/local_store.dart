import 'dart:convert';

import '../models/meeting_models.dart';
import 'file_io.dart' as io;

class LocalStore {
  Future<String> _path(String file) async {
    final dir = await io.defaultAppDataDirectory();
    return io.joinPath(dir, file);
  }

  Future<AppSettings> loadSettings() async {
    try {
      final raw = await io.readTextFile(await _path('settings.json'));
      if (raw == null || raw.trim().isEmpty) return const AppSettings();
      return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    await io.writeTextFileAtomic(
      await _path('settings.json'),
      const JsonEncoder.withIndent('  ').convert(settings.toJson()),
    );
  }

  Future<List<MeetingSession>> loadSessions() async {
    try {
      final raw = await io.readTextFile(await _path('sessions.json'));
      if (raw == null || raw.trim().isEmpty) return _seedDemoSessions();
      final list = jsonDecode(raw) as List;
      return list.whereType<Map<String, dynamic>>().map(MeetingSession.fromJson).toList();
    } catch (_) {
      return _seedDemoSessions();
    }
  }

  Future<void> saveSessions(List<MeetingSession> sessions) async {
    await io.writeTextFileAtomic(
      await _path('sessions.json'),
      const JsonEncoder.withIndent('  ').convert(sessions.map((s) => s.toJson()).toList()),
    );
  }

  Future<List<GlossaryTerm>> loadGlossary() async {
    try {
      final raw = await io.readTextFile(await _path('glossary.json'));
      if (raw == null || raw.trim().isEmpty) return _seedGlossary();
      final list = jsonDecode(raw) as List;
      return list.whereType<Map<String, dynamic>>().map(GlossaryTerm.fromJson).toList();
    } catch (_) {
      return _seedGlossary();
    }
  }

  Future<void> saveGlossary(List<GlossaryTerm> terms) async {
    await io.writeTextFileAtomic(
      await _path('glossary.json'),
      const JsonEncoder.withIndent('  ').convert(terms.map((t) => t.toJson()).toList()),
    );
  }

  List<GlossaryTerm> _seedGlossary() => const [
        GlossaryTerm(
          canonical: 'Thông Âm',
          aliases: ['Thong Am', 'Thông Ẩm'],
          note: 'Tên ứng dụng phiên dịch cuộc gọi',
        ),
        GlossaryTerm(
          canonical: 'Obsidian Vault',
          aliases: ['Obsidian Volt'],
          note: 'Kho ghi chú Markdown cá nhân',
        ),
        GlossaryTerm(
          canonical: 'VB-Cable',
          aliases: ['VB Cable', 'Vi Bi Cable'],
          note: 'Micro ảo Windows cho Zoom / Meet / Teams',
        ),
      ];

  List<MeetingSession> _seedDemoSessions() {
    final now = DateTime.now().subtract(const Duration(hours: 2));
    return [
      MeetingSession(
        id: 'demo-session-01',
        title: 'Cuộc gọi đối tác quốc tế (Zoom — Mẫu trải nghiệm)',
        startedAt: now,
        endedAt: now.add(const Duration(minutes: 18)),
        captureSource: AudioCaptureSource.systemAudio,
        platformHint: 'Zoom',
        entries: const [
          TranscriptEntry(
            id: 'e1',
            timestampSec: 12,
            direction: SpeechDirection.incoming,
            speakerLabel: 'Đối tác (Anh)',
            srcLang: 'en',
            dstLang: 'vi',
            srcText: 'Hi everyone, thanks for joining today. Can you walk us through the delivery timeline?',
            dstText: 'Chào mọi người, cảm ơn đã tham gia hôm nay. Bạn có thể chia sẻ tiến độ bàn giao được không?',
            sourcePlatform: 'Zoom',
          ),
          TranscriptEntry(
            id: 'e2',
            timestampSec: 28,
            direction: SpeechDirection.outgoing,
            speakerLabel: 'Tôi (Tiếng Việt → Anh)',
            srcLang: 'vi',
            dstLang: 'en',
            srcText: 'Chào anh, đội ngũ của chúng tôi sẽ hoàn thiện bản chạy thử vào thứ Sáu tuần này và gửi link kiểm tra ngay.',
            dstText: 'Hello, our team will finish the preview build this Friday and send over the testing link right away.',
            sourcePlatform: 'Zoom',
          ),
          TranscriptEntry(
            id: 'e3',
            timestampSec: 46,
            direction: SpeechDirection.incoming,
            speakerLabel: 'Đối tác (Nhật)',
            srcLang: 'ja',
            dstLang: 'vi',
            srcText: '素晴らしいですね。来週の火曜日に再度確認しましょう。',
            dstText: 'Tuyệt vời lắm. Chúng ta hãy rà soát lại vào thứ Ba tuần sau nhé.',
            sourcePlatform: 'Zoom',
          ),
        ],
        notes: const MeetingNotes(
          title: 'Chốt tiến độ bàn giao bản chạy thử với đối tác Anh – Nhật',
          summary: 'Hai bên thống nhất hoàn tất bản chạy thử vào thứ Sáu tuần này và họp rà soát chi tiết vào thứ Ba tuần kế tiếp.',
          topics: [
            'Tiến độ hoàn thiện bản chạy thử trong tuần này',
            'Lịch họp kiểm duyệt giữa nhóm Việt Nam, Anh và Nhật',
          ],
          conclusions: [
            'Bàn giao link kiểm thử vào thứ Sáu.',
            'Họp rà soát tiếp theo vào thứ Ba tuần sau.',
          ],
          todos: [
            MeetingTodo(text: 'Gửi link bản chạy thử cho đối tác', owner: 'Đội ngũ Việt Nam', timestampSec: 28),
            MeetingTodo(text: 'Đặt lịch họp rà soát thứ Ba tuần sau', owner: 'Đối tác Nhật', timestampSec: 46),
          ],
          terms: ['Bản chạy thử (Preview build)', 'Obsidian Vault'],
          isFinal: true,
        ),
      ),
    ];
  }
}
