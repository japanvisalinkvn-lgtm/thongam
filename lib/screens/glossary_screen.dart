import 'package:flutter/material.dart';

import '../models/meeting_models.dart';
import '../state/app_controller.dart';
import '../theme/thongam_tokens.dart';

/// Màn hình Từ điển Thuật ngữ & Sửa từ nghe nhầm (S10).
class GlossaryScreen extends StatefulWidget {
  const GlossaryScreen({super.key, required this.controller});

  final ThongAmController controller;

  @override
  State<GlossaryScreen> createState() => _GlossaryScreenState();
}

class _GlossaryScreenState extends State<GlossaryScreen> {
  final _canonicalCtrl = TextEditingController();
  final _aliasesCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  @override
  void dispose() {
    _canonicalCtrl.dispose();
    _aliasesCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final canonical = _canonicalCtrl.text.trim();
    if (canonical.isEmpty) return;
    final aliases = _aliasesCtrl.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    await widget.controller.addGlossaryTerm(
      GlossaryTerm(canonical: canonical, aliases: aliases, note: _noteCtrl.text.trim()),
    );
    _canonicalCtrl.clear();
    _aliasesCtrl.clear();
    _noteCtrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final terms = widget.controller.glossary;
    return ListView(
      padding: const EdgeInsets.all(ThongAmTokens.space4),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(ThongAmTokens.space4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Thêm tên riêng hoặc thuật ngữ chuyên ngành', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 6),
                Text(
                  'Thông Âm tự gửi danh sách này vào bộ dịch để giữ chuẩn chính tả khi cuộc gọi pha trộn Tiếng Việt và ngoại ngữ.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _canonicalCtrl,
                  decoration: const InputDecoration(labelText: 'Cách viết đúng (ví dụ: Visalink, KPI, Obsidian)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _aliasesCtrl,
                  decoration: const InputDecoration(labelText: 'Các từ AI hay nghe nhầm (ngăn cách bởi dấu phẩy)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _noteCtrl,
                  decoration: const InputDecoration(labelText: 'Ghi chú ngữ cảnh (tùy chọn)'),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: ThongAmTokens.accent),
                  onPressed: _add,
                  icon: const Icon(Icons.add),
                  label: const Text('Lưu vào từ điển'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: ThongAmTokens.space3),
        Card(
          child: terms.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: Text('Từ điển đang trống.')),
                )
              : ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: terms.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final t = terms[i];
                    return ListTile(
                      title: Text(t.canonical, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(
                        [
                          if (t.aliases.isNotEmpty) 'Thay cho: ${t.aliases.join(", ")}',
                          if (t.note.isNotEmpty) t.note,
                        ].join(' · '),
                      ),
                      trailing: IconButton(
                        tooltip: 'Xóa thuật ngữ',
                        onPressed: () => widget.controller.removeGlossaryTerm(t.canonical),
                        icon: const Icon(Icons.delete_outline, color: ThongAmTokens.danger),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
