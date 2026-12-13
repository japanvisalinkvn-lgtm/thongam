import 'package:flutter/material.dart';

import '../models/ai_provider_config.dart';
import '../models/language_option.dart';
import '../models/meeting_models.dart';
import '../state/app_controller.dart';
import '../theme/thongam_tokens.dart';
import '../widgets/language_picker_sheet.dart';

/// Màn hình chính: Phiên dịch trực tiếp (S02 + S03 + S04 + S05).
/// Hỗ trợ 2 chiều: Nghe cuộc gọi/livestream -> Phụ đề & Biên bản Tiếng Việt,
/// và Nói Tiếng Việt -> Chọn phát ra 1 trong 24 ngôn ngữ tùy ý.
class LiveStudioScreen extends StatefulWidget {
  const LiveStudioScreen({super.key, required this.controller, required this.onOpenSettings});

  final ThongAmController controller;
  final VoidCallback onOpenSettings;

  @override
  State<LiveStudioScreen> createState() => _LiveStudioScreenState();
}

class _LiveStudioScreenState extends State<LiveStudioScreen> {
  final TextEditingController _speakController = TextEditingController();
  bool _mobileShowNotes = false;

  @override
  void dispose() {
    _speakController.dispose();
    super.dispose();
  }

  Future<void> _sendSpokenText() async {
    final text = _speakController.text.trim();
    if (text.isEmpty) return;
    _speakController.clear();
    await widget.controller.speakToTargetLanguage(text);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    if (c.isOverlayCompact) {
      return _buildCompactOverlayMode(context, c);
    }

    final width = MediaQuery.of(context).size.width;
    final isWide = width >= 920;
    final myLang = LanguageCatalog.byCode(c.settings.myLanguage);
    final speakTarget = LanguageCatalog.byCode(c.settings.speakTargetLanguage);
    final aiCfg = c.settings.activeAiConfig();

    return Column(
      children: [
        if (c.bannerMessage != null) _buildBanner(context, c),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(ThongAmTokens.space4),
            children: [
              // 1. Cầu ngôn ngữ: Nói Tiếng Việt -> Chọn nói ra tiếng gì tùy mình
              _buildLanguageBridgeCard(context, c, myLang, speakTarget),
              const SizedBox(height: ThongAmTokens.space3),

              // 2. Thanh điều khiển nghe cuộc gọi / livestream + chọn nguồn âm thanh
              _buildSessionControlBar(context, c, aiCfg),
              const SizedBox(height: ThongAmTokens.space3),

              // 3. Lưu ý trung thực cho Android / Windows
              if (c.capabilities.speakerphoneCallAdvisory.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: ThongAmTokens.space3),
                  child: _InfoStrip(
                    icon: Icons.info_outline,
                    color: ThongAmTokens.accent,
                    text: c.capabilities.speakerphoneCallAdvisory,
                  ),
                ),

              // 4. Khu vực Phụ đề trực tiếp + Biên bản AI
              if (isWide)
                SizedBox(
                  height: 410,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 6, child: _buildTranscriptPanel(context, c)),
                      const SizedBox(width: ThongAmTokens.space3),
                      Expanded(flex: 4, child: _buildNotesPanel(context, c)),
                    ],
                  ),
                )
              else ...[
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Phụ đề trực tiếp'), icon: Icon(Icons.subtitles_outlined)),
                    ButtonSegment(value: true, label: Text('Biên bản AI'), icon: Icon(Icons.summarize_outlined)),
                  ],
                  selected: {_mobileShowNotes},
                  onSelectionChanged: (set) => setState(() => _mobileShowNotes = set.first),
                ),
                const SizedBox(height: ThongAmTokens.space3),
                SizedBox(
                  height: 360,
                  child: _mobileShowNotes
                      ? _buildNotesPanel(context, c)
                      : _buildTranscriptPanel(context, c),
                ),
              ],
              const SizedBox(height: ThongAmTokens.space3),

              // 5. Thanh nói Tiếng Việt -> Dịch & phát ra tiếng nước ngoài đã chọn
              _buildSpeakComposerBar(context, c, myLang, speakTarget),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBanner(BuildContext context, ThongAmController c) {
    final accent = c.bannerIsError ? ThongAmTokens.danger : ThongAmTokens.accent;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: ThongAmTokens.surface,
        border: Border(bottom: BorderSide(color: accent.withValues(alpha: 0.4), width: 2)),
      ),
      child: Row(
        children: [
          Icon(c.bannerIsError ? Icons.error_outline : Icons.check_circle_outline, color: accent, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              c.bannerMessage ?? '',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: accent),
            ),
          ),
          IconButton(
            tooltip: 'Ẩn thông báo',
            visualDensity: VisualDensity.compact,
            onPressed: c.clearBanner,
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _buildLanguageBridgeCard(
    BuildContext context,
    ThongAmController c,
    LanguageOption myLang,
    LanguageOption speakTarget,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(ThongAmTokens.space4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.translate_rounded, color: ThongAmTokens.accent, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Chọn ngôn ngữ nói ra tùy ý (24 ngôn ngữ)',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final picked = await showLanguagePickerSheet(
                      context: context,
                      title: 'Chọn ngôn ngữ muốn nói ra',
                      selectedCode: speakTarget.code,
                    );
                    if (picked != null) await c.setSpeakTargetLanguage(picked.code);
                  },
                  icon: const Icon(Icons.public, size: 18),
                  label: const Text('Tất cả 24 tiếng'),
                ),
              ],
            ),
            const SizedBox(height: ThongAmTokens.space3),
            LayoutBuilder(
              builder: (context, constraints) {
                final stacked = constraints.maxWidth < 520;
                final fromBox = _LanguageRoleTile(
                  label: 'Tôi nói & đọc phụ đề bằng',
                  lang: myLang,
                  badgeColor: ThongAmTokens.accent,
                  onTap: () async {
                    final picked = await showLanguagePickerSheet(
                      context: context,
                      title: 'Ngôn ngữ của tôi',
                      selectedCode: myLang.code,
                    );
                    if (picked != null) await c.setMyLanguage(picked.code);
                  },
                );
                final toBox = _LanguageRoleTile(
                  label: 'Phát ra cho người gọi bằng',
                  lang: speakTarget,
                  badgeColor: ThongAmTokens.speak,
                  onTap: () async {
                    final picked = await showLanguagePickerSheet(
                      context: context,
                      title: 'Chọn ngôn ngữ phát ra cho đối phương',
                      selectedCode: speakTarget.code,
                    );
                    if (picked != null) await c.setSpeakTargetLanguage(picked.code);
                  },
                );
                final swapBtn = IconButton.filledTonal(
                  tooltip: 'Đảo chiều ngôn ngữ',
                  onPressed: c.swapSpeakLanguages,
                  icon: Icon(stacked ? Icons.swap_vert : Icons.swap_horiz),
                );
                if (stacked) {
                  return Column(
                    children: [
                      fromBox,
                      Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: swapBtn),
                      toBox,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: fromBox),
                    Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: swapBtn),
                    Expanded(child: toBox),
                  ],
                );
              },
            ),
            const SizedBox(height: ThongAmTokens.space3),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: LanguageCatalog.quickSpeakCodes.map((code) {
                final lang = LanguageCatalog.byCode(code);
                final selected = speakTarget.code == lang.code;
                return ChoiceChip(
                  label: Text('${lang.vietnameseName.replaceFirst("Tiếng ", "")} (${lang.regionTag})'),
                  selected: selected,
                  selectedColor: ThongAmTokens.speak,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: selected ? ThongAmTokens.onSpeak : ThongAmTokens.text,
                  ),
                  checkmarkColor: ThongAmTokens.onSpeak,
                  onSelected: (_) => c.setSpeakTargetLanguage(lang.code),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSessionControlBar(BuildContext context, ThongAmController c, ActiveAiConfig aiCfg) {
    final availableSources = c.capabilities.supportsAppPlaybackCapture && !c.capabilities.supportsSystemLoopback
        ? [AudioCaptureSource.speakerphoneCall, AudioCaptureSource.appPlayback]
        : [AudioCaptureSource.systemAudio, AudioCaptureSource.hybridRoom, AudioCaptureSource.speakerphoneCall];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(ThongAmTokens.space4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: c.isListening ? ThongAmTokens.danger : ThongAmTokens.accent,
                    foregroundColor: ThongAmTokens.onAccent,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  ),
                  onPressed: c.isListening ? c.stopListening : c.startListening,
                  icon: Icon(c.isListening ? Icons.stop_circle_outlined : Icons.hearing_rounded),
                  label: Text(c.isListening ? 'Kết thúc & tạo biên bản' : 'Bắt đầu nghe cuộc gọi'),
                ),
                OutlinedButton.icon(
                  onPressed: c.toggleOverlayCompact,
                  icon: const Icon(Icons.picture_in_picture_alt_outlined, size: 18),
                  label: const Text('Chế độ Phụ đề Nổi'),
                ),
                OutlinedButton.icon(
                  onPressed: c.isRecordingMic ? null : c.recordCallerVoiceAndTranslate,
                  icon: const Icon(Icons.speaker_phone_rounded, size: 18),
                  label: const Text('Nghe câu đối phương (Loa ngoài)'),
                ),
                OutlinedButton.icon(
                  onPressed: c.simulateForeignCallerSample,
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: const Text('Thử câu đối tác gọi tới'),
                ),
                if (c.settings.excludeFromScreenShare)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: ThongAmTokens.surface,
                      borderRadius: BorderRadius.circular(ThongAmTokens.radiusPill),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.visibility_off_outlined, size: 15, color: ThongAmTokens.accent),
                        SizedBox(width: 6),
                        Text(
                          'Ẩn khỏi chia sẻ màn hình',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ThongAmTokens.accent),
                        ),
                      ],
                    ),
                  ),
                ActionChip(
                  avatar: Icon(
                    aiCfg.isConfigured ? Icons.cloud_done_outlined : Icons.key_off_outlined,
                    size: 16,
                    color: aiCfg.isConfigured ? ThongAmTokens.success : ThongAmTokens.warning,
                  ),
                  label: Text(
                    aiCfg.isConfigured ? aiCfg.provider.displayName : 'Chưa gắn khóa AI (Bấm cài đặt)',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  onPressed: widget.onOpenSettings,
                ),
              ],
            ),
            const SizedBox(height: ThongAmTokens.space3),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: availableSources.map((src) {
                final active = c.selectedSource == src;
                return ChoiceChip(
                  label: Text(src.title),
                  tooltip: src.subtitle,
                  selected: active,
                  selectedColor: ThongAmTokens.accent,
                  checkmarkColor: ThongAmTokens.onAccent,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: active ? ThongAmTokens.onAccent : ThongAmTokens.text,
                  ),
                  onSelected: (_) => c.setCaptureSource(src),
                );
              }).toList(),
            ),
            const SizedBox(height: 6),
            Text(
              'Nguồn hiện tại: ${c.selectedSource.subtitle}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTranscriptPanel(BuildContext context, ThongAmController c) {
    final entries = c.activeSession?.entries ?? const <TranscriptEntry>[];
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
            child: Row(
              children: [
                const Icon(Icons.subtitles_outlined, color: ThongAmTokens.accent, size: 18),
                const SizedBox(width: 8),
                Text('Phụ đề song ngữ trực tiếp (${entries.length})', style: Theme.of(context).textTheme.titleMedium),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: entries.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.graphic_eq_rounded, size: 42, color: ThongAmTokens.textMuted),
                          const SizedBox(height: 10),
                          Text(
                            'Đang sẵn sàng lắng nghe Zoom, Google Meet, Teams, Discord, WhatsApp, YouTube, X Spaces hoặc micro của bạn.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: ThongAmTokens.textMuted),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(14),
                    itemCount: entries.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final entry = entries[index];
                      final isOutgoing = entry.direction == SpeechDirection.outgoing;
                      final tint = isOutgoing ? ThongAmTokens.speak : ThongAmTokens.accent;
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isOutgoing ? ThongAmTokens.surface : Colors.white,
                          borderRadius: BorderRadius.circular(ThongAmTokens.radiusMd),
                          border: Border.all(color: tint.withValues(alpha: 0.35)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  isOutgoing ? Icons.record_voice_over : Icons.headphones,
                                  size: 15,
                                  color: tint,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    entry.speakerLabel,
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: tint),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Đọc lại câu dịch',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => c.replayEntryVoice(entry),
                                  icon: Icon(Icons.volume_up_outlined, size: 18, color: tint),
                                ),
                              ],
                            ),
                            Text(
                              entry.dstText.isNotEmpty ? entry.dstText : entry.srcText,
                              style: TextStyle(
                                fontSize: (c.settings.subtitleFontSize - 4).clamp(15, 24),
                                fontWeight: FontWeight.w600,
                                color: ThongAmTokens.text,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              entry.srcText,
                              style: const TextStyle(fontSize: 13, color: ThongAmTokens.textMuted),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotesPanel(BuildContext context, ThongAmController c) {
    final notes = c.activeSession?.notes ?? const MeetingNotes();
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 8),
            child: Row(
              children: [
                const Icon(Icons.summarize_outlined, color: ThongAmTokens.accent, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text('Biên bản họp AI', style: Theme.of(context).textTheme.titleMedium)),
                TextButton.icon(
                  onPressed: c.isGeneratingNotes ? null : c.generateActiveNotes,
                  icon: c.isGeneratingNotes
                      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.auto_awesome, size: 16),
                  label: const Text('Tổng hợp'),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: notes.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        'Khi cuộc họp có hội thoại, bấm "Tổng hợp" hoặc "Kết thúc" để AI tạo Tóm tắt, Kết luận và Việc cần làm bằng Tiếng Việt.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: ThongAmTokens.textMuted),
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.all(14),
                    children: [
                      if (notes.summary.isNotEmpty) ...[
                        const Text('TÓM TẮT', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: ThongAmTokens.textMuted)),
                        const SizedBox(height: 4),
                        Text(notes.summary, style: Theme.of(context).textTheme.bodyMedium),
                        const SizedBox(height: 12),
                      ],
                      if (notes.conclusions.isNotEmpty) ...[
                        const Text('KẾT LUẬN', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: ThongAmTokens.textMuted)),
                        const SizedBox(height: 4),
                        ...notes.conclusions.map((item) => Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text('• $item'),
                            )),
                        const SizedBox(height: 12),
                      ],
                      if (notes.todos.isNotEmpty) ...[
                        const Text('VIỆC CẦN LÀM', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: ThongAmTokens.textMuted)),
                        const SizedBox(height: 4),
                        ...notes.todos.map((t) => Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text('☐ ${t.text}${t.owner.isNotEmpty ? " (${t.owner})" : ""}'),
                            )),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSpeakComposerBar(
    BuildContext context,
    ThongAmController c,
    LanguageOption myLang,
    LanguageOption speakTarget,
  ) {
    return Card(
      color: ThongAmTokens.surface,
      child: Padding(
        padding: const EdgeInsets.all(ThongAmTokens.space4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.mic_rounded, color: ThongAmTokens.speak, size: 19),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Nói hoặc gõ ${myLang.vietnameseName} → Tự dịch & phát ra ${speakTarget.vietnameseName} (${speakTarget.nativeName})',
                    style: const TextStyle(fontWeight: FontWeight.w700, color: ThongAmTokens.speak, fontSize: 13),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: c.isRecordingMic ? ThongAmTokens.danger : ThongAmTokens.accent,
                    foregroundColor: ThongAmTokens.onAccent,
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
                  ),
                  onPressed: (c.isRecordingMic || c.isTranslatingSpeech) ? null : c.recordMyVoiceAndSpeak,
                  icon: Icon(c.isRecordingMic ? Icons.mic_none_rounded : Icons.mic_rounded, size: 20),
                  label: Text(
                    c.isRecordingMic
                        ? 'Đang nghe ${myLang.vietnameseName}…'
                        : 'Nói Micro ${myLang.vietnameseName} → Phát ${speakTarget.regionTag}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _speakController,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendSpokenText(),
                    decoration: InputDecoration(
                      hintText: 'Ví dụ: Xin chào, tôi gửi báo giá mới nhất trong hôm nay nhé…',
                      suffixIcon: IconButton(
                        tooltip: 'Xóa ô nhập',
                        onPressed: _speakController.clear,
                        icon: const Icon(Icons.clear, size: 18),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: ThongAmTokens.speak,
                    foregroundColor: ThongAmTokens.onSpeak,
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                  ),
                  onPressed: c.isTranslatingSpeech ? null : _sendSpokenText,
                  icon: c.isTranslatingSpeech
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: ThongAmTokens.onSpeak),
                        )
                      : const Icon(Icons.record_voice_over_rounded, size: 19),
                  label: Text('Phát ${speakTarget.regionTag}'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Chế độ Phụ đề Nổi nền tối tương phản cao (S04 — AAA 17:1).
  Widget _buildCompactOverlayMode(BuildContext context, ThongAmController c) {
    final latest = (c.activeSession?.entries.isNotEmpty ?? false) ? c.activeSession!.entries.last : null;
    final speakTarget = LanguageCatalog.byCode(c.settings.speakTargetLanguage);

    return Container(
      color: ThongAmTokens.overlayBg,
      padding: const EdgeInsets.all(ThongAmTokens.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: ThongAmTokens.overlaySurface,
                  borderRadius: BorderRadius.circular(ThongAmTokens.radiusPill),
                ),
                child: Text(
                  c.isListening ? '● Đang nghe trực tiếp' : '● Chế độ Phụ đề Nổi',
                  style: const TextStyle(color: ThongAmTokens.overlayAccent, fontWeight: FontWeight.w700, fontSize: 12),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Phát ra: ${speakTarget.vietnameseName}',
                style: const TextStyle(color: ThongAmTokens.overlaySub, fontSize: 12),
              ),
              const Spacer(),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: ThongAmTokens.overlayText),
                onPressed: c.toggleOverlayCompact,
                icon: const Icon(Icons.fullscreen_exit, size: 18),
                label: const Text('Mở giao diện đầy đủ'),
              ),
            ],
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: ThongAmTokens.overlaySurface,
              borderRadius: BorderRadius.circular(ThongAmTokens.radiusLg),
            ),
            child: latest == null
                ? const Text(
                    'Phụ đề song ngữ sẽ nổi rõ tại đây khi cuộc gọi hoặc livestream có giọng nói…',
                    style: TextStyle(color: ThongAmTokens.overlaySub, fontSize: 18),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        latest.speakerLabel,
                        style: const TextStyle(color: ThongAmTokens.overlayAccent, fontSize: 13, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        latest.dstText.isNotEmpty ? latest.dstText : latest.srcText,
                        style: TextStyle(
                          color: ThongAmTokens.overlayText,
                          fontSize: c.settings.subtitleFontSize,
                          fontWeight: FontWeight.w700,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        latest.srcText,
                        style: const TextStyle(color: ThongAmTokens.overlaySub, fontSize: 15),
                      ),
                    ],
                  ),
          ),
          const Spacer(),
          Row(
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: ThongAmTokens.overlayAccent,
                  foregroundColor: ThongAmTokens.overlayBg,
                ),
                onPressed: c.simulateForeignCallerSample,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Thử câu phụ đề'),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: ThongAmTokens.overlayText,
                  side: const BorderSide(color: ThongAmTokens.overlaySub),
                ),
                onPressed: () async {
                  final picked = await showLanguagePickerSheet(
                    context: context,
                    title: 'Đổi ngôn ngữ nói ra',
                    selectedCode: speakTarget.code,
                  );
                  if (picked != null) await c.setSpeakTargetLanguage(picked.code);
                },
                icon: const Icon(Icons.language),
                label: Text('Đổi tiếng (${speakTarget.regionTag})'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LanguageRoleTile extends StatelessWidget {
  const _LanguageRoleTile({
    required this.label,
    required this.lang,
    required this.badgeColor,
    required this.onTap,
  });

  final String label;
  final LanguageOption lang;
  final Color badgeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(ThongAmTokens.radiusMd),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: ThongAmTokens.surface,
          borderRadius: BorderRadius.circular(ThongAmTokens.radiusMd),
          border: Border.all(color: badgeColor.withValues(alpha: 0.45)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: badgeColor,
                borderRadius: BorderRadius.circular(ThongAmTokens.radiusSm),
              ),
              child: Text(
                lang.regionTag,
                style: const TextStyle(color: ThongAmTokens.onAccent, fontSize: 11, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(fontSize: 11, color: ThongAmTokens.textMuted)),
                  Text(
                    lang.vietnameseName,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: ThongAmTokens.text),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const Icon(Icons.keyboard_arrow_down_rounded, color: ThongAmTokens.textMuted),
          ],
        ),
      ),
    );
  }
}

class _InfoStrip extends StatelessWidget {
  const _InfoStrip({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: ThongAmTokens.surface,
        borderRadius: BorderRadius.circular(ThongAmTokens.radiusSm),
        border: Border(left: BorderSide(color: color, width: 4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: const TextStyle(fontSize: 13, color: ThongAmTokens.text)),
          ),
        ],
      ),
    );
  }
}
