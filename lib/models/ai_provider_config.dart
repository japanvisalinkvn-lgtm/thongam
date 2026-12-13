enum AiProviderId {
  freeCloud,
  gemini,
  openrouter,
  openai,
  ling,
  localCustom,
}

extension AiProviderMeta on AiProviderId {
  String get key => switch (this) {
        AiProviderId.freeCloud => 'free_cloud',
        AiProviderId.gemini => 'gemini',
        AiProviderId.openrouter => 'openrouter',
        AiProviderId.openai => 'openai',
        AiProviderId.ling => 'ling',
        AiProviderId.localCustom => 'local_custom',
      };

  String get displayName => switch (this) {
        AiProviderId.freeCloud => 'Đám mây Miễn phí 24/7 (Không cần khóa)',
        AiProviderId.gemini => 'Google Gemini API',
        AiProviderId.openrouter => 'OpenRouter (Đa mô hình)',
        AiProviderId.openai => 'OpenAI (GPT-4o & TTS)',
        AiProviderId.ling => 'Ling / Ming (Ant Group)',
        AiProviderId.localCustom => 'Cục bộ / Tương thích OpenAI (Ollama, Whisper, vLLM)',
      };

  String get shortDescription => switch (this) {
        AiProviderId.freeCloud =>
          'Hoạt động 24/7 trên cả Điện thoại (4G/5G/Wi-Fi) lẫn Laptop mà không cần khóa API và không cần bật máy chủ riêng',
        AiProviderId.gemini => 'Hiểu tiếng Việt & 24+ ngôn ngữ rất tốt, dễ lấy khóa tại AI Studio',
        AiProviderId.openrouter => 'Một khóa duy nhất dùng được Gemini, Qwen Omni, GPT và giọng đọc TTS',
        AiProviderId.openai => 'Hỗ trợ GPT-4o, Whisper và giọng đọc đa ngôn ngữ tự nhiên',
        AiProviderId.ling => 'Độ trễ thấp cho nghe-dịch 1 bước, phù hợp cuộc họp Trung–Anh–Nhật',
        AiProviderId.localCustom =>
          'Chạy trên máy chủ nội bộ của riêng bạn (Ollama / Whisper / vLLM) khi cần riêng tư tối đa',
      };

  String get defaultBaseUrl => switch (this) {
        AiProviderId.freeCloud => 'https://text.pollinations.ai/openai',
        AiProviderId.gemini => 'https://generativelanguage.googleapis.com/v1beta',
        AiProviderId.openrouter => 'https://openrouter.ai/api/v1',
        AiProviderId.openai => 'https://api.openai.com/v1',
        AiProviderId.ling => 'https://api.ant-ling.com/v1',
        AiProviderId.localCustom => 'http://localhost:11434/v1',
      };

  String get keyPortalUrl => switch (this) {
        AiProviderId.freeCloud => 'Tích hợp sẵn 24/7 — không cần đăng ký',
        AiProviderId.gemini => 'https://aistudio.google.com/apikey',
        AiProviderId.openrouter => 'https://openrouter.ai/settings/keys',
        AiProviderId.openai => 'https://platform.openai.com/api-keys',
        AiProviderId.ling => 'https://chat.ant-ling.com/platform/api',
        AiProviderId.localCustom => 'http://localhost:11434',
      };

  String get defaultHearModel => switch (this) {
        AiProviderId.freeCloud => 'openai',
        AiProviderId.gemini => 'gemini-2.5-flash',
        AiProviderId.openrouter => 'google/gemini-2.5-flash',
        AiProviderId.openai => 'gpt-4o-mini-audio-preview',
        AiProviderId.ling => 'Ming-3.0-audio-flash',
        AiProviderId.localCustom => 'qwen2.5:3b',
      };

  String get defaultTextModel => switch (this) {
        AiProviderId.freeCloud => 'openai',
        AiProviderId.gemini => 'gemini-2.5-flash',
        AiProviderId.openrouter => 'google/gemini-2.5-flash',
        AiProviderId.openai => 'gpt-4o-mini',
        AiProviderId.ling => 'Ling-3.1-flash',
        AiProviderId.localCustom => 'qwen2.5:3b',
      };

  String get defaultVoiceModel => switch (this) {
        AiProviderId.freeCloud => 'device-tts',
        AiProviderId.gemini => 'device-tts',
        AiProviderId.openrouter => 'device-tts',
        AiProviderId.openai => 'gpt-4o-mini-tts',
        AiProviderId.ling => 'Ming-3.0-tts-0.5B',
        AiProviderId.localCustom => 'device-tts',
      };

  bool get requiresApiKey =>
      this != AiProviderId.freeCloud && this != AiProviderId.localCustom;

  static AiProviderId fromKey(String? raw) {
    for (final p in AiProviderId.values) {
      if (p.key == raw) return p;
    }
    return AiProviderId.freeCloud;
  }
}

class ProviderCredential {
  const ProviderCredential({
    this.apiKey = '',
    this.baseUrl = '',
    this.hearModel = '',
    this.textModel = '',
    this.notesModel = '',
    this.voiceModel = '',
    this.voiceName = 'alloy',
  });

  final String apiKey;
  final String baseUrl;
  final String hearModel;
  final String textModel;
  final String notesModel;
  final String voiceModel;
  final String voiceName;

  ProviderCredential copyWith({
    String? apiKey,
    String? baseUrl,
    String? hearModel,
    String? textModel,
    String? notesModel,
    String? voiceModel,
    String? voiceName,
  }) {
    return ProviderCredential(
      apiKey: apiKey ?? this.apiKey,
      baseUrl: baseUrl ?? this.baseUrl,
      hearModel: hearModel ?? this.hearModel,
      textModel: textModel ?? this.textModel,
      notesModel: notesModel ?? this.notesModel,
      voiceModel: voiceModel ?? this.voiceModel,
      voiceName: voiceName ?? this.voiceName,
    );
  }

  Map<String, dynamic> toJson() => {
        'apiKey': apiKey,
        'baseUrl': baseUrl,
        'hearModel': hearModel,
        'textModel': textModel,
        'notesModel': notesModel,
        'voiceModel': voiceModel,
        'voiceName': voiceName,
      };

  factory ProviderCredential.fromJson(Map<String, dynamic> json) {
    return ProviderCredential(
      apiKey: (json['apiKey'] as String?) ?? '',
      baseUrl: (json['baseUrl'] as String?) ?? '',
      hearModel: (json['hearModel'] as String?) ?? '',
      textModel: (json['textModel'] as String?) ?? '',
      notesModel: (json['notesModel'] as String?) ?? '',
      voiceModel: (json['voiceModel'] as String?) ?? '',
      voiceName: (json['voiceName'] as String?) ?? 'alloy',
    );
  }
}

class ActiveAiConfig {
  const ActiveAiConfig({
    required this.provider,
    required this.apiKey,
    required this.baseUrl,
    required this.hearModel,
    required this.textModel,
    required this.notesModel,
    required this.voiceModel,
    required this.voiceName,
    required this.strictLocalOnly,
  });

  final AiProviderId provider;
  final String apiKey;
  final String baseUrl;
  final String hearModel;
  final String textModel;
  final String notesModel;
  final String voiceModel;
  final String voiceName;
  final bool strictLocalOnly;

  bool get isConfigured => !provider.requiresApiKey || apiKey.trim().isNotEmpty;

  String get normalizedBaseUrl {
    final raw = baseUrl.trim().isEmpty ? provider.defaultBaseUrl : baseUrl.trim();
    return raw.endsWith('/') ? raw.substring(0, raw.length - 1) : raw;
  }
}
