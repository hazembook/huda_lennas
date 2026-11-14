import 'catalog.dart';

const _colorLabels = ['أخضر', 'أزرق', 'وردي', 'بنفسجي'];

class TextAnnotation {
  const TextAnnotation({
    required this.id,
    required this.episodeId,
    required this.episodeTitle,
    required this.startWord,
    required this.endWord,
    required this.paragraphIndex,
    required this.timestampSeconds,
    required this.excerpt,
    required this.colorIndex,
    required this.note,
    required this.updatedAt,
  });

  final String id;
  final String episodeId;
  final String episodeTitle;
  final int startWord;
  final int endWord;
  final int paragraphIndex;
  final double timestampSeconds;
  final String excerpt;
  final int colorIndex;
  final String note;
  final DateTime updatedAt;

  bool get hasNote => note.trim().isNotEmpty;
  String get surahId => episodeId.split('/').first;

  TextAnnotation copyWith({
    int? startWord,
    int? endWord,
    int? paragraphIndex,
    double? timestampSeconds,
    String? excerpt,
    int? colorIndex,
    String? note,
    DateTime? updatedAt,
  }) {
    return TextAnnotation(
      id: id,
      episodeId: episodeId,
      episodeTitle: episodeTitle,
      startWord: startWord ?? this.startWord,
      endWord: endWord ?? this.endWord,
      paragraphIndex: paragraphIndex ?? this.paragraphIndex,
      timestampSeconds: timestampSeconds ?? this.timestampSeconds,
      excerpt: excerpt ?? this.excerpt,
      colorIndex: colorIndex ?? this.colorIndex,
      note: note ?? this.note,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'episodeId': episodeId,
    'episodeTitle': episodeTitle,
    'startWord': startWord,
    'endWord': endWord,
    'paragraphIndex': paragraphIndex,
    'timestampSeconds': timestampSeconds,
    'excerpt': excerpt,
    'colorIndex': colorIndex,
    'note': note,
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory TextAnnotation.fromJson(Map<String, dynamic> json) {
    return TextAnnotation(
      id: json['id'] as String,
      episodeId: json['episodeId'] as String,
      episodeTitle: json['episodeTitle'] as String? ?? '',
      startWord: json['startWord'] as int,
      endWord: json['endWord'] as int,
      paragraphIndex: json['paragraphIndex'] as int? ?? 0,
      timestampSeconds: (json['timestampSeconds'] as num?)?.toDouble() ?? 0.0,
      excerpt: json['excerpt'] as String? ?? '',
      colorIndex: json['colorIndex'] as int? ?? 0,
      note: json['note'] as String? ?? '',
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );
  }
}

String _surahHeading(TextAnnotation item) {
  final match = RegExp(r'سورة\s+([^\s()]+)').firstMatch(item.episodeTitle);
  if (match != null) return 'سورة ${match.group(1)}';
  return item.surahId;
}

String _episodeHeading(TextAnnotation item) =>
    item.episodeTitle.isEmpty ? item.episodeId : item.episodeTitle;

void _writeEntry(StringBuffer buffer, TextAnnotation item) {
  final time = formatDuration(item.timestampSeconds);
  final kind = item.hasNote ? 'ملاحظة' : 'تمييز';
  final color = _colorLabels[item.colorIndex % _colorLabels.length];
  buffer
    ..writeln()
    ..writeln('**`$time` · $kind** *($color)*')
    ..writeln()
    ..writeln('> ${item.excerpt}');

  if (item.hasNote) {
    final note = item.note.trim();
    if (note.contains('\n')) {
      buffer.writeln('\n**الفائدة:**\n\n$note');
    } else {
      buffer.writeln('\n**الفائدة:** $note');
    }
  }
}

Map<String, String> surahMarkdownFiles(List<TextAnnotation> items) {
  final bySurah = <String, List<TextAnnotation>>{};
  for (final item in items) {
    bySurah.putIfAbsent(item.surahId, () => []).add(item);
  }

  final files = <String, String>{};
  for (final entry in bySurah.entries) {
    final sorted = [...entry.value]
      ..sort((a, b) {
        final ep = a.episodeId.compareTo(b.episodeId);
        return ep != 0 ? ep : a.startWord.compareTo(b.startWord);
      });
    final surahName = _surahHeading(sorted.first);
    final noteCount = sorted.where((e) => e.hasNote).length;
    final buffer = StringBuffer()
      ..writeln('# $surahName — فوائدي وملاحظاتي')
      ..writeln()
      ..writeln('*إجمالي العناصر: ${sorted.length} · الملاحظات: $noteCount*');

    String? currentEpisode;
    var firstInEpisode = true;
    for (final item in sorted) {
      if (item.episodeId != currentEpisode) {
        currentEpisode = item.episodeId;
        firstInEpisode = true;
        buffer.writeln('\n## ${_episodeHeading(item)}');
      }
      if (!firstInEpisode) {
        buffer.writeln('\n---');
      }
      firstInEpisode = false;
      _writeEntry(buffer, item);
    }
    files['${entry.key}.md'] = '${buffer.toString().trimRight()}\n';
  }
  return files;
}

String annotationsToMarkdown(List<TextAnnotation> items) {
  if (items.isEmpty) return '';
  final sorted = [...items]
    ..sort((a, b) {
      final ep = a.episodeId.compareTo(b.episodeId);
      return ep != 0 ? ep : a.startWord.compareTo(b.startWord);
    });

  final noteCount = sorted.where((e) => e.hasNote).length;
  final buffer = StringBuffer()
    ..writeln('# فوائدي وملاحظاتي — هُدًى لِّلنَّاسِ')
    ..writeln()
    ..writeln('*إجمالي العناصر: ${sorted.length} · الملاحظات: $noteCount*');

  String? currentSurah;
  String? currentEpisode;
  var firstInEpisode = true;

  for (final item in sorted) {
    final surah = _surahHeading(item);
    if (surah != currentSurah) {
      currentSurah = surah;
      currentEpisode = null;
      buffer.writeln('\n## $surah');
    }

    if (item.episodeId != currentEpisode) {
      currentEpisode = item.episodeId;
      firstInEpisode = true;
      buffer.writeln('\n### ${_episodeHeading(item)}');
    }

    if (!firstInEpisode) {
      buffer.writeln('\n---');
    }
    firstInEpisode = false;
    _writeEntry(buffer, item);
  }

  return buffer.toString().trimRight();
}
