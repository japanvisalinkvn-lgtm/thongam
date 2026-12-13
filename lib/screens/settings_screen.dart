import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/ai_provider_config.dart';
import '../state/app_controller.dart';
import '../theme/thongam_tokens.dart';

/// Màn hình Cài đặt Đa Nhà Cung Cấp AI (5 Providers), Âm thanh VB-Cable & Obsidian Vault (S09 + S11).
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.controller});

  final ThongAmController controller;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _apiKeyCtrl = TextEditingController();
  final _baseUrlCtrl = TextEditingController();
  final _hearModelCtrl = TextEditingController();
  final _textModelCtrl = TextEditingController();
  final _voiceModelCtrl = TextEditingController();
  final _obsidianCtrl = TextEditingController();
  bool _hideKey = true;
  AiProviderId? _loadedProvider;

  @override
  void initState() {
    super.initState();
    _syncFieldsFromController();
  }

  void _syncFieldsFromController() {
    final s = widget.controller.settings;
    final p = s.activeProvider;
    final cred = s.credentials[p.key] ?? const ProviderCredential();
    _loadedProvider = p;
    _apiKeyCtrl.text = cred.apiKey;
    _baseUrlCtrl.text = cred.baseUrl.isEmpty ? p.defaultBaseUrl : cred.baseUrl;
    _hearModelCtrl.text = cred.hearModel.isEmpty ? p.defaultHearModel : cred.hearModel;
    _textModelCtrl.text = cred.textModel.isEmpty ? p.defaultTextModel : cred.textModel;
    _voiceModelCtrl.text = cred.voiceModel.isEmpty ? p.defaultVoiceModel : cred.voiceModel;
    _obsidianCtrl.text = s.obsidianFolderPath;
  }

  Future<void> _saveProviderFields() async {
    final c = widget.controller;
    final p = c.settings.activeProvider;
    final updatedCreds = Map<String, ProviderCredential>.from(c.settings.credentials);
    updatedCreds[p.key] = ProviderCredential(
      apiKey: _apiKeyCtrl.text.trim(),
      baseUrl: _baseUrlCtrl.text.trim(),
      hearModel: _hearModelCtrl.text.trim(),
      textModel: _textModelCtrl.text.trim(),
      notesModel: _textModelCtrl.text.trim(),
      voiceModel: _voiceModelCtrl.text.trim(),
    );
    await c.updateSettings(
      c.settings.copyWith(
        credentials: updatedCreds,
        obsidianFolderPath: _obsidianCtrl.text.trim(),
      ),
    );
  }

  @override
  void dispose() {
    _apiKeyCtrl.dispose();
    _baseUrlCtrl.dispose();
    _hearModelCtrl.dispose();
    _textModelCtrl.dispose();
    _voiceModelCtrl.dispose();
    _obsidianCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final s = c.settings;
    if (_loadedProvider != s.activeProvider) {
      _syncFieldsFromController();
    }

    return ListView(
      padding: const EdgeInsets.all(ThongAmTokens.space4),
      children: [
        // 1. Chọn nhà cung cấp AI (5 providers)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(ThongAmTokens.space4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Dịch vụ AI (Đa nhà cung cấp)', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 6),
                Text(
                  'Chuyển linh hoạt giữa Gemini, OpenRouter, OpenAI, Ling và máy chủ cục bộ (Ollama / Whisper / vLLM). Khóa API lưu riêng cho từng hãng.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: AiProviderId.values.map((provider) {
                    final active = s.activeProvider == provider;
                    return ChoiceChip(
                      label: Text(provider.displayName),
                      selected: active,
                      selectedColor: ThongAmTokens.accent,
                      checkmarkColor: ThongAmTokens.onAccent,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: active ? ThongAmTokens.onAccent : ThongAmTokens.text,
                      ),
                      onSelected: (_) async {
                        await _saveProviderFields();
                        await c.updateSettings(c.settings.copyWith(activeProvider: provider));
                        setState(_syncFieldsFromController);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ThongAmTokens.surface,
                    borderRadius: BorderRadius.circular(ThongAmTokens.radiusSm),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.activeProvider.shortDescription, style: const TextStyle(fontSize: 13)),
                      const SizedBox(height: 4),
                      Text(
                        'Cổng lấy khóa: ${s.activeProvider.keyPortalUrl}',
                        style: const TextStyle(fontSize: 12, color: ThongAmTokens.accent, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                if (s.activeProvider != AiProviderId.freeCloud) ...[
                  const SizedBox(height: 14),
                  TextField(
                    controller: _apiKeyCtrl,
                    obscureText: _hideKey,
                    decoration: InputDecoration(
                      labelText: s.activeProvider.requiresApiKey
                          ? 'Khóa API (${s.activeProvider.displayName})'
                          : 'Khóa API (tùy chọn cho máy chủ cục bộ)',
                      suffixIcon: IconButton(
                        tooltip: _hideKey ? 'Hiện khóa' : 'Ẩn khóa',
                        onPressed: () => setState(() => _hideKey = !_hideKey),
                        icon: Icon(_hideKey ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _baseUrlCtrl,
                    decoration: const InputDecoration(labelText: 'Địa chỉ Base URL'),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _hearModelCtrl,
                          decoration: const InputDecoration(labelText: 'Mô hình Nghe (Audio → Dịch)'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _textModelCtrl,
                          decoration: const InputDecoration(labelText: 'Mô hình Dịch Nói & Biên bản'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _voiceModelCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Mô hình Giọng đọc TTS (để "device-tts" nếu dùng giọng có sẵn của thiết bị)',
                    ),
                  ),
                ],
                if (s.activeProvider == AiProviderId.localCustom) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ActionChip(
                        avatar: const Icon(Icons.laptop_windows, size: 16, color: ThongAmTokens.accent),
                        label: const Text('Ollama trên Laptop này (localhost)'),
                        onPressed: () {
                          _baseUrlCtrl.text = 'http://localhost:11434/v1';
                          _hearModelCtrl.text = 'qwen2.5:3b';
                          _textModelCtrl.text = 'qwen2.5:3b';
                          _saveProviderFields();
                        },
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.wifi_rounded, size: 16, color: ThongAmTokens.speak),
                        label: const Text('Điện thoại nối Wi-Fi tới Laptop (192.168.0.104)'),
                        onPressed: () {
                          _baseUrlCtrl.text = 'http://192.168.0.104:11434/v1';
                          _hearModelCtrl.text = 'qwen2.5:3b';
                          _textModelCtrl.text = 'qwen2.5:3b';
                          _saveProviderFields();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Chỉ gửi âm thanh & văn bản tới máy chủ cục bộ của tôi'),
                    subtitle: const Text('Không gửi bất kỳ dữ liệu nào ra các dịch vụ đám mây bên ngoài'),
                    value: s.strictLocalOnly,
                    onChanged: (v) => c.updateSettings(s.copyWith(strictLocalOnly: v)),
                  ),
                ],
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: ThongAmTokens.accent),
                      onPressed: () async {
                        await _saveProviderFields();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Đã lưu cấu hình AI.')),
                          );
                        }
                      },
                      icon: const Icon(Icons.save_outlined, size: 18),
                      label: const Text('Lưu cấu hình'),
                    ),
                    OutlinedButton.icon(
                      onPressed: c.isCheckingConnection
                          ? null
                          : () async {
                              await _saveProviderFields();
                              await c.testAiConnection();
                            },
                      icon: c.isCheckingConnection
                          ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.network_check_rounded, size: 18),
                      label: const Text('Kiểm tra kết nối'),
                    ),
                  ],
                ),
                if (c.lastConnectionCheck != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    c.lastConnectionCheck!.message,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: c.lastConnectionCheck!.ok ? ThongAmTokens.success : ThongAmTokens.danger,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: ThongAmTokens.space3),

        // 2. Âm thanh, Cửa sổ nổi & Quyền riêng tư
        Card(
          child: Padding(
            padding: const EdgeInsets.all(ThongAmTokens.space4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Âm thanh, Hiển thị & Bảo mật', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Ẩn cửa sổ Thông Âm khi chia sẻ màn hình / chụp ảnh'),
                  subtitle: const Text('Dùng WDA_EXCLUDEFROMCAPTURE trên Windows và FLAG_SECURE trên Android'),
                  value: s.excludeFromScreenShare,
                  onChanged: (v) => c.updateSettings(s.copyWith(excludeFromScreenShare: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tự động đọc to giọng đã dịch khi nói Tiếng Việt'),
                  subtitle: const Text('Phát ra micro ảo VB-Cable (Laptop) hoặc Loa ngoài (Android)'),
                  value: s.autoSpeakTranslation,
                  onChanged: (v) => c.updateSettings(s.copyWith(autoSpeakTranslation: v)),
                ),
                Row(
                  children: [
                    const Text('Cỡ chữ phụ đề nổi: ', style: TextStyle(fontWeight: FontWeight.w600)),
                    Text('${s.subtitleFontSize.round()} px', style: const TextStyle(color: ThongAmTokens.accent, fontWeight: FontWeight.w700)),
                  ],
                ),
                Slider(
                  min: 18,
                  max: 32,
                  divisions: 14,
                  value: s.subtitleFontSize,
                  onChanged: (v) => c.updateSettings(s.copyWith(subtitleFontSize: v)),
                ),
                const Divider(),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Thiết bị âm thanh & Micro ảo (${c.capabilities.platformName})',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: c.refreshAudioDevices,
                      icon: const Icon(Icons.refresh, size: 17),
                      label: const Text('Quét lại'),
                    ),
                  ],
                ),
                Text(
                  c.capabilities.hasVirtualCableInstalled
                      ? 'Đã phát hiện VB-Cable trên Windows — chọn "CABLE Output" làm Micro trong Zoom, Meet, Teams, Discord, WhatsApp Desktop.'
                      : 'Chưa thấy micro ảo VB-Cable (chỉ cần trên Laptop Windows khi muốn phát giọng dịch kín vào cuộc gọi). Trên Android dùng chế độ Loa ngoài.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: ThongAmTokens.space3),

        // 3. Kết nối Obsidian Vault
        Card(
          child: Padding(
            padding: const EdgeInsets.all(ThongAmTokens.space4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Xuất biên bản sang Obsidian Vault', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                TextField(
                  controller: _obsidianCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Đường dẫn thư mục lưu Markdown trong Obsidian Vault',
                    hintText: r'Ví dụ: G:\bộ não 2 của dưỡng\não 2 của dưỡng\ThongAm',
                  ),
                  onChanged: (_) => _saveProviderFields(),
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tự động xuất file Markdown mỗi khi kết thúc cuộc họp'),
                  subtitle: const Text('Ghi an toàn (temp → rename), kèm YAML frontmatter và không bao giờ ghi đè file lạ'),
                  value: s.autoExportObsidian,
                  onChanged: (v) async {
                    await _saveProviderFields();
                    await c.updateSettings(c.settings.copyWith(autoExportObsidian: v));
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: ThongAmTokens.space3),

        // 4. Liên kết Đám mây GitHub 24/7 (Web HTTPS + APK Android + EXE Windows)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(ThongAmTokens.space4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Tải bản Cài đặt & Truy cập 24/7 trên GitHub', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 6),
                Text(
                  'Dùng trực tuyến 24/7 hoặc tải bộ cài độc lập về Điện thoại Android và Laptop Windows (hoạt động cả khi tắt máy ở nhà).',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                _buildCopyLinkRow(
                  context,
                  label: 'Web 24/7 (HTTPS):',
                  url: 'https://japanvisalinkvn-lgtm.github.io/thongam/',
                ),
                const SizedBox(height: 8),
                _buildCopyLinkRow(
                  context,
                  label: 'Tải Android (.apk):',
                  url: 'https://github.com/japanvisalinkvn-lgtm/thongam/releases/latest/download/ThongAm-Android.apk',
                ),
                const SizedBox(height: 8),
                _buildCopyLinkRow(
                  context,
                  label: 'Tải Windows (.zip):',
                  url: 'https://github.com/japanvisalinkvn-lgtm/thongam/releases/latest/download/ThongAm-Windows-x64.zip',
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCopyLinkRow(BuildContext context, {required String label, required String url}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: ThongAmTokens.surface,
        borderRadius: BorderRadius.circular(ThongAmTokens.radiusSm),
      ),
      child: Row(
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
          const SizedBox(width: 8),
          Expanded(
            child: SelectableText(
              url,
              style: const TextStyle(fontSize: 12, color: ThongAmTokens.accent),
            ),
          ),
          IconButton(
            tooltip: 'Sao chép liên kết',
            visualDensity: VisualDensity.compact,
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: url));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Đã sao chép: $url')),
                );
              }
            },
            icon: const Icon(Icons.copy_rounded, size: 17, color: ThongAmTokens.accent),
          ),
        ],
      ),
    );
  }
}
