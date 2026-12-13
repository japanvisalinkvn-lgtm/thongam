import 'package:flutter/material.dart';

import '../models/language_option.dart';
import '../theme/thongam_tokens.dart';

/// Hộp chọn ngôn ngữ trong 24 ngôn ngữ có tìm kiếm tiếng Việt không dấu.
Future<LanguageOption?> showLanguagePickerSheet({
  required BuildContext context,
  required String title,
  required String selectedCode,
}) {
  return showModalBottomSheet<LanguageOption>(
    context: context,
    isScrollControlled: true,
    backgroundColor: ThongAmTokens.bg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(ThongAmTokens.radiusLg)),
    ),
    builder: (ctx) => _LanguagePickerBody(title: title, selectedCode: selectedCode),
  );
}

class _LanguagePickerBody extends StatefulWidget {
  const _LanguagePickerBody({required this.title, required this.selectedCode});

  final String title;
  final String selectedCode;

  @override
  State<_LanguagePickerBody> createState() => _LanguagePickerBodyState();
}

class _LanguagePickerBodyState extends State<_LanguagePickerBody> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final filtered = LanguageCatalog.all.where((l) => l.matchesQuery(_query)).toList();

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.78,
        child: Padding(
          padding: const EdgeInsets.all(ThongAmTokens.space4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
                  ),
                  IconButton(
                    tooltip: 'Đóng',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: ThongAmTokens.space3),
              TextField(
                autofocus: true,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Tìm nhanh: Anh, Trung, Nhật, Hàn, Nga, Thái, Pháp…',
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
              const SizedBox(height: ThongAmTokens.space3),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          'Không tìm thấy ngôn ngữ phù hợp với "$_query".',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: ThongAmTokens.textMuted),
                        ),
                      )
                    : ListView.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final lang = filtered[index];
                          final selected = lang.code == widget.selectedCode;
                          return ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(ThongAmTokens.radiusSm),
                            ),
                            selected: selected,
                            selectedTileColor: ThongAmTokens.surface,
                            leading: Container(
                              width: 44,
                              height: 32,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: selected ? ThongAmTokens.accent : ThongAmTokens.surface,
                                borderRadius: BorderRadius.circular(ThongAmTokens.radiusSm),
                              ),
                              child: Text(
                                lang.regionTag,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: selected ? ThongAmTokens.onAccent : ThongAmTokens.text,
                                ),
                              ),
                            ),
                            title: Text(
                              lang.vietnameseName,
                              style: const TextStyle(fontWeight: FontWeight.w600, color: ThongAmTokens.text),
                            ),
                            subtitle: Text(
                              '${lang.nativeName} · ${lang.code}',
                              style: const TextStyle(color: ThongAmTokens.textMuted, fontSize: 12),
                            ),
                            trailing: selected
                                ? const Icon(Icons.check_circle, color: ThongAmTokens.accent)
                                : const Icon(Icons.chevron_right, color: ThongAmTokens.textMuted),
                            onTap: () => Navigator.of(context).pop(lang),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
