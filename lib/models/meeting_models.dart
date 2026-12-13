import 'ai_provider_config.dart';

enum SpeechDirection {
  incoming, // Người gọi / Livestream nói -> dịch sang Tiếng Việt (hoặc ngôn ngữ tôi hiểu)
  outgoing, // Tôi nói Tiếng Việt -> dịch & đọc ra ngôn ngữ tôi chọn
}

enum AudioCaptureSource {
  systemAudio, // Laptop: WASAPI loopback (Zoom, Meet, Teams, Discord, WhatsApp Desktop, YouTube, X Spaces)
  appPlayback, // Android: AudioPlaybackCapture (YouTube, X Spaces, TikTok, Livestream)
  speakerphoneCall, // Android: Loa ngoài + Micro cho cuộc gọi WhatsApp, Zoom, Meet, Teams, Zalo
  hybridRoom, // Laptop: Âm thanh máy tính + Micro phòng họp
}

extension AudioCaptureSourceLabel on AudioCaptureSource {
  String get key => name;

  String get title => switch (this) {
        AudioCaptureSource.systemAudio => 'Âm thanh máy tính',
        AudioCaptureSource.appPlayback => 'Âm thanh App / Livestream',
        AudioCaptureSource.speakerphoneCall => 'Cuộc gọi Loa ngoài / Đối thoại',
        AudioCaptureSource.hybridRoom => 'Họp kết hợp (Máy + Phòng)',
      };

  String get subtitle => switch (this) {
        AudioCaptureSource.systemAudio => 'Zoom, Meet, Teams, Discord, WhatsApp Desktop, YouTube, X Spaces',
        AudioCaptureSource.appPlayback => 'YouTube, X Spaces, TikTok, Twitch, trình duyệt (Android 10+)',
        AudioCaptureSource.speakerphoneCall => 'Bật loa ngoài khi gọi WhatsApp, Zoom, Meet, Teams, Zalo trên điện thoại',
        AudioCaptureSource.hybridRoom => 'Nghe đồng thời người gọi trực tuyến và người nói trong phòng',
      };

  static AudioCaptureSource fromKey(String? raw) {
    for (final v in AudioCaptureSource.values) {
      if (v.name == raw) return v;
    }
    return AudioCaptureSource.systemAudio;
  }
}

class TranscriptEntry {
  const TranscriptEntry({
    required this.id,
    required this.timestampSec,
    required this.direction,
    required this.speakerLabel,
    required this.srcLang,
    required this.dstLang,
    required this.srcText,
    required this.dstText,
    this.sourcePlatform = '',
  });

  final String id;
  final double timestampSec;
  final SpeechDirection direction;
  final String speakerLabel;
  final String srcLang;
  final String dstLang;
  final String srcText;
  final String dstText;
  final String sourcePlatform;

  TranscriptEntry copyWith({
    String? speakerLabel,
    String? srcText,
    String? dstText,
  }) {
    return TranscriptEntry(
      id: id,
      timestampSec: timestampSec,
      direction: direction,
      speakerLabel: speakerLabel ?? this.speakerLabel,
      srcLang: srcLang,
      dstLang: dstLang,
      srcText: srcText ?? this.srcText,
      dstText: dstText ?? this.dstText,
      sourcePlatform: sourcePlatform,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'timestampSec': timestampSec,
        'direction': direction.name,
        'speakerLabel': speakerLabel,
        'srcLang': srcLang,
        'dstLang': dstLang,
        'srcText': srcText,
        'dstText': dstText,
        'sourcePlatform': sourcePlatform,
      };

  factory TranscriptEntry.fromJson(Map<String, dynamic> json) {
    return TranscriptEntry(
      id: (json['id'] as String?) ?? '',
      timestampSec: (json['timestampSec'] as num?)?.toDouble() ?? 0,
      direction: json['direction'] == 'outgoing'
          ? SpeechDirection.outgoing
          : SpeechDirection.incoming,
      speakerLabel: (json['speakerLabel'] as String?) ?? 'Đối phương',
      srcLang: (json['srcLang'] as String?) ?? 'en',
      dstLang: (json['dstLang'] as String?) ?? 'vi',
      srcText: (json['srcText'] as String?) ?? '',
      dstText: (json['dstText'] as String?) ?? '',
      sourcePlatform: (json['sourcePlatform'] as String?) ?? '',
    );
  }
}

class MeetingTodo {
  const MeetingTodo({required this.text, this.owner = '', this.timestampSec});

  final String text;
  final String owner;
  final double? timestampSec;

  Map<String, dynamic> toJson() => {
        'text': text,
        'owner': owner,
        if (timestampSec != null) 'timestampSec': timestampSec,
      };

  factory MeetingTodo.fromJson(Map<String, dynamic> json) => MeetingTodo(
        text: (json['text'] as String?) ?? '',
        owner: (json['owner'] as String?) ?? '',
        timestampSec: (json['timestampSec'] as num?)?.toDouble(),
      );
}

class MeetingNotes {
  const MeetingNotes({
    this.title = '',
    this.summary = '',
    this.topics = const [],
    this.conclusions = const [],
    this.todos = const [],
    this.terms = const [],
    this.isFinal = false,
  });

  final String title;
  final String summary;
  final List<String> topics;
  final List<String> conclusions;
  final List<MeetingTodo> todos;
  final List<String> terms;
  final bool isFinal;

  bool get isEmpty => summary.trim().isEmpty && topics.isEmpty && conclusions.isEmpty;

  Map<String, dynamic> toJson() => {
        'title': title,
        'summary': summary,
        'topics': topics,
        'conclusions': conclusions,
        'todos': todos.map((t) => t.toJson()).toList(),
        'terms': terms,
        'isFinal': isFinal,
      };

  factory MeetingNotes.fromJson(Map<String, dynamic> json) {
    return MeetingNotes(
      title: (json['title'] as String?) ?? '',
      summary: (json['summary'] as String?) ?? '',
      topics: ((json['topics'] as List?) ?? const []).map((e) => '$e').toList(),
      conclusions: ((json['conclusions'] as List?) ?? const []).map((e) => '$e').toList(),
      todos: ((json['todos'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(MeetingTodo.fromJson)
          .toList(),
      terms: ((json['terms'] as List?) ?? const []).map((e) => '$e').toList(),
      isFinal: (json['isFinal'] as bool?) ?? false,
    );
  }
}

class MeetingSession {
  const MeetingSession({
    required this.id,
    required this.title,
    required this.startedAt,
    this.endedAt,
    required this.captureSource,
    this.platformHint = 'Zoom / Meet / WhatsApp',
    this.entries = const [],
    this.notes = const MeetingNotes(),
  });

  final String id;
  final String title;
  final DateTime startedAt;
  final DateTime? endedAt;
  final AudioCaptureSource captureSource;
  final String platformHint;
  final List<TranscriptEntry> entries;
  final MeetingNotes notes;

  Duration get duration => (endedAt ?? DateTime.now()).difference(startedAt);

  List<String> get languages {
    final set = <String>{};
    for (final e in entries) {
      if (e.srcLang.isNotEmpty) set.add(e.srcLang);
      if (e.dstLang.isNotEmpty) set.add(e.dstLang);
    }
    final list = set.toList()..sort();
    return list;
  }

  MeetingSession copyWith({
    String? title,
    DateTime? endedAt,
    List<TranscriptEntry>? entries,
    MeetingNotes? notes,
  }) {
    return MeetingSession(
      id: id,
      title: title ?? this.title,
      startedAt: startedAt,
      endedAt: endedAt ?? this.endedAt,
      captureSource: captureSource,
      platformHint: platformHint,
      entries: entries ?? this.entries,
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'startedAt': startedAt.toIso8601String(),
        if (endedAt != null) 'endedAt': endedAt!.toIso8601String(),
        'captureSource': captureSource.key,
        'platformHint': platformHint,
        'entries': entries.map((e) => e.toJson()).toList(),
        'notes': notes.toJson(),
      };

  factory MeetingSession.fromJson(Map<String, dynamic> json) {
    return MeetingSession(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Cuộc họp không tên',
      startedAt: DateTime.tryParse((json['startedAt'] as String?) ?? '') ?? DateTime.now(),
      endedAt: json['endedAt'] is String ? DateTime.tryParse(json['endedAt'] as String) : null,
      captureSource: AudioCaptureSourceLabel.fromKey(json['captureSource'] as String?),
      platformHint: (json['platformHint'] as String?) ?? '',
      entries: ((json['entries'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(TranscriptEntry.fromJson)
          .toList(),
      notes: json['notes'] is Map<String, dynamic>
          ? MeetingNotes.fromJson(json['notes'] as Map<String, dynamic>)
          : const MeetingNotes(),
    );
  }
}

class GlossaryTerm {
  const GlossaryTerm({
    required this.canonical,
    this.aliases = const [],
    this.note = '',
  });

  final String canonical;
  final List<String> aliases;
  final String note;

  Map<String, dynamic> toJson() => {
        'canonical': canonical,
        'aliases': aliases,
        'note': note,
      };

  factory GlossaryTerm.fromJson(Map<String, dynamic> json) => GlossaryTerm(
        canonical: (json['canonical'] as String?) ?? '',
        aliases: ((json['aliases'] as List?) ?? const []).map((e) => '$e').toList(),
        note: (json['note'] as String?) ?? '',
      );
}

class AppSettings {
  const AppSettings({
    this.activeProvider = AiProviderId.freeCloud,
    this.credentials = const {},
    this.myLanguage = 'vi',
    this.speakTargetLanguage = 'en',
    this.listenTargetLanguage = 'vi',
    this.notesLanguage = 'vi',
    this.excludeFromScreenShare = true,
    this.alwaysOnTop = true,
    this.autoSpeakTranslation = true,
    this.strictLocalOnly = false,
    this.subtitleFontSize = 22,
    this.obsidianFolderPath = '',
    this.autoExportObsidian = false,
    this.onboarded = false,
  });

  final AiProviderId activeProvider;
  final Map<String, ProviderCredential> credentials;
  final String myLanguage;
  final String speakTargetLanguage;
  final String listenTargetLanguage;
  final String notesLanguage;
  final bool excludeFromScreenShare;
  final bool alwaysOnTop;
  final bool autoSpeakTranslation;
  final bool strictLocalOnly;
  final double subtitleFontSize;
  final String obsidianFolderPath;
  final bool autoExportObsidian;
  final bool onboarded;

  ActiveAiConfig activeAiConfig() {
    final cred = credentials[activeProvider.key] ?? const ProviderCredential();
    return ActiveAiConfig(
      provider: activeProvider,
      apiKey: cred.apiKey,
      baseUrl: cred.baseUrl.isEmpty ? activeProvider.defaultBaseUrl : cred.baseUrl,
      hearModel: cred.hearModel.isEmpty ? activeProvider.defaultHearModel : cred.hearModel,
      textModel: cred.textModel.isEmpty ? activeProvider.defaultTextModel : cred.textModel,
      notesModel: cred.notesModel.isEmpty
          ? (cred.textModel.isEmpty ? activeProvider.defaultTextModel : cred.textModel)
          : cred.notesModel,
      voiceModel: cred.voiceModel.isEmpty ? activeProvider.defaultVoiceModel : cred.voiceModel,
      voiceName: cred.voiceName.isEmpty ? 'alloy' : cred.voiceName,
      strictLocalOnly: strictLocalOnly && activeProvider == AiProviderId.localCustom,
    );
  }

  AppSettings copyWith({
    AiProviderId? activeProvider,
    Map<String, ProviderCredential>? credentials,
    String? myLanguage,
    String? speakTargetLanguage,
    String? listenTargetLanguage,
    String? notesLanguage,
    bool? excludeFromScreenShare,
    bool? alwaysOnTop,
    bool? autoSpeakTranslation,
    bool? strictLocalOnly,
    double? subtitleFontSize,
    String? obsidianFolderPath,
    bool? autoExportObsidian,
    bool? onboarded,
  }) {
    return AppSettings(
      activeProvider: activeProvider ?? this.activeProvider,
      credentials: credentials ?? this.credentials,
      myLanguage: myLanguage ?? this.myLanguage,
      speakTargetLanguage: speakTargetLanguage ?? this.speakTargetLanguage,
      listenTargetLanguage: listenTargetLanguage ?? this.listenTargetLanguage,
      notesLanguage: notesLanguage ?? this.notesLanguage,
      excludeFromScreenShare: excludeFromScreenShare ?? this.excludeFromScreenShare,
      alwaysOnTop: alwaysOnTop ?? this.alwaysOnTop,
      autoSpeakTranslation: autoSpeakTranslation ?? this.autoSpeakTranslation,
      strictLocalOnly: strictLocalOnly ?? this.strictLocalOnly,
      subtitleFontSize: subtitleFontSize ?? this.subtitleFontSize,
      obsidianFolderPath: obsidianFolderPath ?? this.obsidianFolderPath,
      autoExportObsidian: autoExportObsidian ?? this.autoExportObsidian,
      onboarded: onboarded ?? this.onboarded,
    );
  }

  Map<String, dynamic> toJson() => {
        'activeProvider': activeProvider.key,
        'credentials': credentials.map((k, v) => MapEntry(k, v.toJson())),
        'myLanguage': myLanguage,
        'speakTargetLanguage': speakTargetLanguage,
        'listenTargetLanguage': listenTargetLanguage,
        'notesLanguage': notesLanguage,
        'excludeFromScreenShare': excludeFromScreenShare,
        'alwaysOnTop': alwaysOnTop,
        'autoSpeakTranslation': autoSpeakTranslation,
        'strictLocalOnly': strictLocalOnly,
        'subtitleFontSize': subtitleFontSize,
        'obsidianFolderPath': obsidianFolderPath,
        'autoExportObsidian': autoExportObsidian,
        'onboarded': onboarded,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final rawCreds = (json['credentials'] as Map?) ?? const {};
    final creds = <String, ProviderCredential>{};
    rawCreds.forEach((k, v) {
      if (v is Map<String, dynamic>) {
        creds['$k'] = ProviderCredential.fromJson(v);
      }
    });
    return AppSettings(
      activeProvider: AiProviderMeta.fromKey(json['activeProvider'] as String?),
      credentials: creds,
      myLanguage: (json['myLanguage'] as String?) ?? 'vi',
      speakTargetLanguage: (json['speakTargetLanguage'] as String?) ?? 'en',
      listenTargetLanguage: (json['listenTargetLanguage'] as String?) ?? 'vi',
      notesLanguage: (json['notesLanguage'] as String?) ?? 'vi',
      excludeFromScreenShare: (json['excludeFromScreenShare'] as bool?) ?? true,
      alwaysOnTop: (json['alwaysOnTop'] as bool?) ?? true,
      autoSpeakTranslation: (json['autoSpeakTranslation'] as bool?) ?? true,
      strictLocalOnly: (json['strictLocalOnly'] as bool?) ?? false,
      subtitleFontSize: (json['subtitleFontSize'] as num?)?.toDouble() ?? 22,
      obsidianFolderPath: (json['obsidianFolderPath'] as String?) ?? '',
      autoExportObsidian: (json['autoExportObsidian'] as bool?) ?? false,
      onboarded: (json['onboarded'] as bool?) ?? false,
    );
  }
}
