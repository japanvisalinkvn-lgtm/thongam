import 'dart:convert';

import '../models/meeting_models.dart';
import 'file_io.dart' as io;

/// Xuất biên bản họp chuẩn Obsidian Flavored Markdown (YAML frontmatter + ghi nguyên tử) và phụ đề SRT.
class ObsidianExporter {
  const ObsidianExporter._();

  static String renderMarkdown(MeetingSession session) {
    final ended = session.endedAt ?? session.startedAt;
    final minutes = ended.difference(session.startedAt).inMinutes.clamp(0, 99999);
    final title = session.notes.title.trim().isNotEmpty ? session.notes.title.trim() : session.title;
    final notesStatus = session.notes.isEmpty
        ? 'none'
        : session.notes.isFinal
            ? 'final'
            : 'draft';

    final buf = StringBuffer()
      ..writeln('---')
      ..writeln('thongam: 1')
      ..writeln('id: ${_quote(session.id)}')
      ..writeln('title: ${_quote(title)}')
      ..writeln('started: ${_quote(_localIso(session.startedAt))}')
      ..writeln('ended: ${_quote(_localIso(ended))}')
      ..writeln('minutes: $minutes')
      ..writeln('languages: [${session.languages.map(_quote).join(", ")}]')
      ..writeln('source: ${_quote(session.captureSource.key)}')
      ..writeln('notes: ${_quote(notesStatus)}')
      ..writeln('tags: ["thongam", "bien-ban-hop"]')
      ..writeln('---')
      ..writeln()
      ..writeln('# $title')
      ..writeln();

    if (!session.notes.isEmpty) {
      if (session.notes.summary.trim().isNotEmpty) {
        buf
          ..writeln('## Tóm tắt')
          ..writeln(session.notes.summary.trim())
          ..writeln();
      }
      if (session.notes.topics.isNotEmpty) {
        buf.writeln('## Chủ đề chính');
        for (final topic in session.notes.topics) {
          buf.writeln('- $topic');
        }
        buf.writeln();
      }
      if (session.notes.conclusions.isNotEmpty) {
        buf.writeln('## Kết luận');
        for (final c in session.notes.conclusions) {
          buf.writeln('- $c');
        }
        buf.writeln();
      }
      if (session.notes.todos.isNotEmpty) {
        buf.writeln('## Việc cần làm');
        for (final todo in session.notes.todos) {
          final ownerSuffix = todo.owner.trim().isNotEmpty ? ' *(Phụ trách: ${todo.owner.trim()})*' : '';
          buf.writeln('- [ ] ${todo.text}$ownerSuffix');
        }
        buf.writeln();
      }
      if (session.notes.terms.isNotEmpty) {
        buf.writeln('## Thuật ngữ & Tên riêng');
        for (final term in session.notes.terms) {
          buf.writeln('- $term');
        }
        buf.writeln();
      }
    }

    buf.writeln('## Bản ghi song ngữ');
    for (final line in session.entries) {
      final arrow = line.direction == SpeechDirection.outgoing ? '🗣️' : '🎧';
      buf.writeln('- **${_clock(line.timestampSec)}** $arrow **${line.speakerLabel}** (`${line.srcLang} → ${line.dstLang}`):');
      buf.writeln('  - Gốc: ${line.srcText}');
      if (line.dstText.trim().isNotEmpty) {
        buf.writeln('  - Dịch: ${line.dstText}');
      }
    }
    return buf.toString();
  }

  static String renderSrt(MeetingSession session) {
    final buf = StringBuffer();
    for (var i = 0; i < session.entries.length; i++) {
      final line = session.entries[i];
      final start = line.timestampSec;
      final end = (i + 1 < session.entries.length)
          ? (session.entries[i + 1].timestampSec - 0.1).clamp(start + 1.5, start + 8.0)
          : start + 4.0;
      buf
        ..writeln('${i + 1}')
        ..writeln('${_srtTime(start)} --> ${_srtTime(end)}')
        ..writeln(line.dstText.trim().isNotEmpty ? line.dstText.trim() : line.srcText.trim())
        ..writeln(line.srcText.trim())
        ..writeln();
    }
    return buf.toString();
  }

  /// Tạo tên file an toàn cho Windows/Android/Obsidian, tối đa 120 byte UTF-8 đúng ranh giới ký tự tiếng Việt.
  static String safeFileStem(MeetingSession session) {
    final dt = session.startedAt.toLocal();
    final datePrefix =
        '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} '
        '${dt.hour.toString().padLeft(2, '0')}${dt.minute.toString().padLeft(2, '0')}';

    final rawTitle = session.notes.title.trim().isNotEmpty ? session.notes.title.trim() : session.title;
    final sanitized = rawTitle
        .replaceAll(RegExp(r'[/\\:*?"<>|#^[\]\x00-\x1F]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .replaceAll(RegExp(r'^[.\s]+|[.\s]+$'), '');

    final trimmedTitle = _truncateUtf8(sanitized, 120);
    return trimmedTitle.isEmpty ? datePrefix : '$datePrefix $trimmedTitle';
  }

  static Future<String> saveToFolder(MeetingSession session, String folderPath) async {
    final stem = safeFileStem(session);
    var candidate = '$stem.md';
    var counter = 2;
    while (await io.fileExists(io.joinPath(folderPath, candidate))) {
      candidate = '$stem $counter.md';
      counter++;
    }
    final fullPath = io.joinPath(folderPath, candidate);
    await io.writeTextFileAtomic(fullPath, renderMarkdown(session));
    return fullPath;
  }

  static String _truncateUtf8(String input, int maxBytes) {
    final bytes = utf8.encode(input);
    if (bytes.length <= maxBytes) return input;
    final out = StringBuffer();
    var used = 0;
    for (final rune in input.runes) {
      final ch = String.fromCharCode(rune);
      final len = utf8.encode(ch).length;
      if (used + len > maxBytes) break;
      out.write(ch);
      used += len;
    }
    return out.toString().replaceAll(RegExp(r'[.\s]+$'), '');
  }

  static String _quote(String s) => jsonEncode(s);

  static String _localIso(DateTime dt) {
    final local = dt.toLocal();
    final off = local.timeZoneOffset;
    final sign = off.isNegative ? '-' : '+';
    final hh = off.inHours.abs().toString().padLeft(2, '0');
    final mm = (off.inMinutes.abs() % 60).toString().padLeft(2, '0');
    final y = local.year.toString().padLeft(4, '0');
    final mo = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    final h = local.hour.toString().padLeft(2, '0');
    final mi = local.minute.toString().padLeft(2, '0');
    final s = local.second.toString().padLeft(2, '0');
    return '$y-$mo-${d}T$h:$mi:$s$sign$hh:$mm';
  }

  static String _clock(double sec) {
    final total = sec.isNegative ? 0 : sec.floor();
    final h = total ~/ 3600;
    final m = (total % 3600) ~/ 60;
    final s = total % 60;
    if (h > 0) return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  static String _srtTime(double sec) {
    final msTotal = (sec.isNegative ? 0 : (sec * 1000).round());
    final h = (msTotal ~/ 3600000).toString().padLeft(2, '0');
    final m = ((msTotal % 3600000) ~/ 60000).toString().padLeft(2, '0');
    final s = ((msTotal % 60000) ~/ 1000).toString().padLeft(2, '0');
    final ms = (msTotal % 1000).toString().padLeft(3, '0');
    return '$h:$m:$s,$ms';
  }
}
