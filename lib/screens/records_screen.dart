import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/meeting_models.dart';
import '../services/obsidian_exporter.dart';
import '../state/app_controller.dart';
import '../theme/thongam_tokens.dart';

/// Màn hình Kho Biên Bản & Xuất Obsidian / SRT (S06).
class RecordsScreen extends StatefulWidget {
  const RecordsScreen({super.key, required this.controller});

  final ThongAmController controller;

  @override
  State<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends State<RecordsScreen> {
  String _search = '';
  String? _selectedId;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final filtered = c.sessions.where((s) {
      if (_search.trim().isEmpty) return true;
      final q = _search.toLowerCase();
      if (s.title.toLowerCase().contains(q) || s.notes.summary.toLowerCase().contains(q)) return true;
      return s.entries.any(
        (e) => e.srcText.toLowerCase().contains(q) || e.dstText.toLowerCase().contains(q),
      );
    }).toList();

    final selected = filtered.isEmpty
        ? null
        : filtered.firstWhere((s) => s.id == _selectedId, orElse: () => filtered.first);

    final isWide = MediaQuery.of(context).size.width >= 860;

    return Padding(
      padding: const EdgeInsets.all(ThongAmTokens.space4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Tìm trong tiêu đề, biên bản hoặc nội dung đối thoại…',
                  ),
                  onChanged: (v) => setState(() => _search = v),
                ),
              ),
            ],
          ),
          const SizedBox(height: ThongAmTokens.space3),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      'Chưa có cuộc họp nào khớp từ khóa. Bấm "Bắt đầu nghe" để tạo biên bản đầu tiên.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: ThongAmTokens.textMuted),
                    ),
                  )
                : isWide
                    ? Row(
                        children: [
                          SizedBox(width: 320, child: _buildList(filtered, selected)),
                          const SizedBox(width: ThongAmTokens.space3),
                          Expanded(child: _buildDetail(context, c, selected!)),
                        ],
                      )
                    : Column(
                        children: [
                          SizedBox(height: 150, child: _buildList(filtered, selected)),
                          const SizedBox(height: ThongAmTokens.space3),
                          Expanded(child: _buildDetail(context, c, selected!)),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(List<MeetingSession> items, MeetingSession? selected) {
    return Card(
      child: ListView.separated(
        padding: const EdgeInsets.all(8),
        itemCount: items.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, i) {
          final s = items[i];
          final active = s.id == selected?.id;
          return ListTile(
            selected: active,
            selectedTileColor: ThongAmTokens.surface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(ThongAmTokens.radiusSm)),
            title: Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(
              '${s.entries.length} câu · ${s.languages.join(" / ")} · ${s.captureSource.title}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: ThongAmTokens.textMuted),
            ),
            onTap: () => setState(() => _selectedId = s.id),
          );
        },
      ),
    );
  }

  Widget _buildDetail(BuildContext context, ThongAmController c, MeetingSession session) {
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(ThongAmTokens.space4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(session.title, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(
                  'Tên file Obsidian: ${ObsidianExporter.safeFileStem(session)}.md',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: ThongAmTokens.accent),
                      onPressed: () async {
                        final md = ObsidianExporter.renderMarkdown(session);
                        await Clipboard.setData(ClipboardData(text: md));
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Đã sao chép Markdown kèm YAML frontmatter chuẩn Obsidian.')),
                          );
                        }
                      },
                      icon: const Icon(Icons.copy_all_rounded, size: 17),
                      label: const Text('Copy Markdown Obsidian'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final srt = ObsidianExporter.renderSrt(session);
                        await Clipboard.setData(ClipboardData(text: srt));
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Đã sao chép phụ đề song ngữ định dạng SRT.')),
                          );
                        }
                      },
                      icon: const Icon(Icons.subtitles_outlined, size: 17),
                      label: const Text('Copy SRT'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => c.exportSessionToObsidian(session),
                      icon: const Icon(Icons.folder_open_outlined, size: 17),
                      label: const Text('Lưu vào thư mục Obsidian'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(ThongAmTokens.space4),
              children: [
                if (!session.notes.isEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: ThongAmTokens.surface,
                      borderRadius: BorderRadius.circular(ThongAmTokens.radiusMd),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('TÓM TẮT BIÊN BẢN', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: ThongAmTokens.accent)),
                        const SizedBox(height: 6),
                        Text(session.notes.summary),
                        if (session.notes.conclusions.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          const Text('KẾT LUẬN', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: ThongAmTokens.textMuted)),
                          ...session.notes.conclusions.map((item) => Text('• $item')),
                        ],
                        if (session.notes.todos.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          const Text('VIỆC CẦN LÀM', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: ThongAmTokens.textMuted)),
                          ...session.notes.todos.map((t) => Text('☐ ${t.text}${t.owner.isNotEmpty ? " — ${t.owner}" : ""}')),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                const Text('BẢN GHI SONG NGỮ', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: ThongAmTokens.textMuted)),
                const SizedBox(height: 8),
                ...session.entries.map((e) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${e.speakerLabel} (${e.srcLang} → ${e.dstLang})',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: e.direction == SpeechDirection.outgoing ? ThongAmTokens.speak : ThongAmTokens.accent,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(e.dstText.isNotEmpty ? e.dstText : e.srcText, style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text(e.srcText, style: const TextStyle(fontSize: 13, color: ThongAmTokens.textMuted)),
                        ],
                      ),
                    )),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
