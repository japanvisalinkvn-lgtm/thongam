/// Danh mục 24 ngôn ngữ ưu tiên cho người dùng Việt Nam giao tiếp toàn cầu.
class LanguageOption {
  const LanguageOption({
    required this.code,
    required this.vietnameseName,
    required this.nativeName,
    required this.englishName,
    required this.ttsLocale,
    required this.regionTag,
  });

  final String code;
  final String vietnameseName;
  final String nativeName;
  final String englishName;
  final String ttsLocale;
  final String regionTag;

  bool matchesQuery(String rawQuery) {
    final q = _stripVietnameseDiacritics(rawQuery.trim().toLowerCase());
    if (q.isEmpty) return true;
    final haystack = _stripVietnameseDiacritics(
      '$code $vietnameseName $nativeName $englishName $regionTag'.toLowerCase(),
    );
    return haystack.contains(q);
  }
}

class LanguageCatalog {
  const LanguageCatalog._();

  static const List<LanguageOption> all = [
    LanguageOption(
      code: 'vi',
      vietnameseName: 'Tiếng Việt',
      nativeName: 'Tiếng Việt',
      englishName: 'Vietnamese',
      ttsLocale: 'vi-VN',
      regionTag: 'VN',
    ),
    LanguageOption(
      code: 'en',
      vietnameseName: 'Tiếng Anh',
      nativeName: 'English',
      englishName: 'English',
      ttsLocale: 'en-US',
      regionTag: 'US/UK',
    ),
    LanguageOption(
      code: 'zh-CN',
      vietnameseName: 'Tiếng Trung (Giản thể)',
      nativeName: '简体中文',
      englishName: 'Simplified Chinese',
      ttsLocale: 'zh-CN',
      regionTag: 'CN',
    ),
    LanguageOption(
      code: 'zh-TW',
      vietnameseName: 'Tiếng Trung (Phồn thể)',
      nativeName: '繁體中文',
      englishName: 'Traditional Chinese',
      ttsLocale: 'zh-TW',
      regionTag: 'TW',
    ),
    LanguageOption(
      code: 'ja',
      vietnameseName: 'Tiếng Nhật',
      nativeName: '日本語',
      englishName: 'Japanese',
      ttsLocale: 'ja-JP',
      regionTag: 'JP',
    ),
    LanguageOption(
      code: 'ko',
      vietnameseName: 'Tiếng Hàn',
      nativeName: '한국어',
      englishName: 'Korean',
      ttsLocale: 'ko-KR',
      regionTag: 'KR',
    ),
    LanguageOption(
      code: 'fr',
      vietnameseName: 'Tiếng Pháp',
      nativeName: 'Français',
      englishName: 'French',
      ttsLocale: 'fr-FR',
      regionTag: 'FR',
    ),
    LanguageOption(
      code: 'de',
      vietnameseName: 'Tiếng Đức',
      nativeName: 'Deutsch',
      englishName: 'German',
      ttsLocale: 'de-DE',
      regionTag: 'DE',
    ),
    LanguageOption(
      code: 'es',
      vietnameseName: 'Tiếng Tây Ban Nha',
      nativeName: 'Español',
      englishName: 'Spanish',
      ttsLocale: 'es-ES',
      regionTag: 'ES',
    ),
    LanguageOption(
      code: 'ru',
      vietnameseName: 'Tiếng Nga',
      nativeName: 'Русский',
      englishName: 'Russian',
      ttsLocale: 'ru-RU',
      regionTag: 'RU',
    ),
    LanguageOption(
      code: 'th',
      vietnameseName: 'Tiếng Thái',
      nativeName: 'ภาษาไทย',
      englishName: 'Thai',
      ttsLocale: 'th-TH',
      regionTag: 'TH',
    ),
    LanguageOption(
      code: 'pt',
      vietnameseName: 'Tiếng Bồ Đào Nha',
      nativeName: 'Português',
      englishName: 'Portuguese',
      ttsLocale: 'pt-BR',
      regionTag: 'BR/PT',
    ),
    LanguageOption(
      code: 'it',
      vietnameseName: 'Tiếng Ý',
      nativeName: 'Italiano',
      englishName: 'Italian',
      ttsLocale: 'it-IT',
      regionTag: 'IT',
    ),
    LanguageOption(
      code: 'id',
      vietnameseName: 'Tiếng Indonesia',
      nativeName: 'Bahasa Indonesia',
      englishName: 'Indonesian',
      ttsLocale: 'id-ID',
      regionTag: 'ID',
    ),
    LanguageOption(
      code: 'ms',
      vietnameseName: 'Tiếng Malaysia',
      nativeName: 'Bahasa Melayu',
      englishName: 'Malay',
      ttsLocale: 'ms-MY',
      regionTag: 'MY',
    ),
    LanguageOption(
      code: 'ar',
      vietnameseName: 'Tiếng Ả Rập',
      nativeName: 'العربية',
      englishName: 'Arabic',
      ttsLocale: 'ar-SA',
      regionTag: 'AR',
    ),
    LanguageOption(
      code: 'hi',
      vietnameseName: 'Tiếng Hindi',
      nativeName: 'हिन्दी',
      englishName: 'Hindi',
      ttsLocale: 'hi-IN',
      regionTag: 'IN',
    ),
    LanguageOption(
      code: 'lo',
      vietnameseName: 'Tiếng Lào',
      nativeName: 'ພາສາລາວ',
      englishName: 'Lao',
      ttsLocale: 'lo-LA',
      regionTag: 'LA',
    ),
    LanguageOption(
      code: 'km',
      vietnameseName: 'Tiếng Khmer',
      nativeName: 'ភាសាខ្មែរ',
      englishName: 'Khmer',
      ttsLocale: 'km-KH',
      regionTag: 'KH',
    ),
    LanguageOption(
      code: 'pl',
      vietnameseName: 'Tiếng Ba Lan',
      nativeName: 'Polski',
      englishName: 'Polish',
      ttsLocale: 'pl-PL',
      regionTag: 'PL',
    ),
    LanguageOption(
      code: 'tr',
      vietnameseName: 'Tiếng Thổ Nhĩ Kỳ',
      nativeName: 'Türkçe',
      englishName: 'Turkish',
      ttsLocale: 'tr-TR',
      regionTag: 'TR',
    ),
    LanguageOption(
      code: 'nl',
      vietnameseName: 'Tiếng Hà Lan',
      nativeName: 'Nederlands',
      englishName: 'Dutch',
      ttsLocale: 'nl-NL',
      regionTag: 'NL',
    ),
    LanguageOption(
      code: 'sv',
      vietnameseName: 'Tiếng Thụy Điển',
      nativeName: 'Svenska',
      englishName: 'Swedish',
      ttsLocale: 'sv-SE',
      regionTag: 'SE',
    ),
    LanguageOption(
      code: 'uk',
      vietnameseName: 'Tiếng Ukraina',
      nativeName: 'Українська',
      englishName: 'Ukrainian',
      ttsLocale: 'uk-UA',
      regionTag: 'UA',
    ),
  ];

  /// Các ngôn ngữ xuất nhanh hay dùng nhất khi nói Tiếng Việt ra quốc tế.
  static const List<String> quickSpeakCodes = [
    'en',
    'zh-CN',
    'ja',
    'ko',
    'fr',
    'de',
    'es',
    'ru',
    'th',
  ];

  static LanguageOption byCode(String code) {
    final normalized = normalizeCode(code);
    for (final lang in all) {
      if (lang.code.toLowerCase() == normalized.toLowerCase()) return lang;
    }
    final head = normalized.split('-').first.toLowerCase();
    for (final lang in all) {
      if (lang.code.split('-').first.toLowerCase() == head) return lang;
    }
    return all.first;
  }

  static String normalizeCode(String raw) {
    final cleaned = raw.trim().replaceAll('_', '-');
    if (cleaned.isEmpty) return 'en';
    final lower = cleaned.toLowerCase();
    if (lower.startsWith('zh') || lower.startsWith('cmn')) {
      if (lower.contains('tw') || lower.contains('hant') || lower.contains('hk')) {
        return 'zh-TW';
      }
      return 'zh-CN';
    }
    return lower.split('-').first;
  }
}

String _stripVietnameseDiacritics(String input) {
  const Map<String, String> groups = {
    'a': 'àáạảãâầấậẩẫăằắặẳẵ',
    'e': 'èéẹẻẽêềếệểễ',
    'i': 'ìíịỉĩ',
    'o': 'òóọỏõôồốộổỗơờớợởỡ',
    'u': 'ùúụủũưừứựửữ',
    'y': 'ỳýỵỷỹ',
    'd': 'đ',
  };
  var result = input;
  groups.forEach((plain, accented) {
    for (var i = 0; i < accented.length; i++) {
      result = result.replaceAll(accented[i], plain);
    }
  });
  return result;
}
