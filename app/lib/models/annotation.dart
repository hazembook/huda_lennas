import 'catalog.dart';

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

String annotationsToMarkdown(List<TextAnnotation> items) {
  if (items.isEmpty) return '';
  final sorted = [...items]
    ..sort((a, b) {
      final ep = a.episodeId.compareTo(b.episodeId);
      return ep != 0 ? ep : a.startWord.compareTo(b.startWord);
    });

  final buffer = StringBuffer('# فوائدي وملاحظاتي — هُدًى لِّلنَّاسِ\n');
  String? currentEpisode;
  for (final item in sorted) {
    if (item.episodeId != currentEpisode) {
      currentEpisode = item.episodeId;
      final heading = item.episodeTitle.isEmpty
          ? item.episodeId
          : item.episodeTitle;
      buffer.writeln('\n## $heading\n');
    }
    final time = formatDuration(item.timestampSeconds);
    buffer.writeln('> ${item.excerpt} ($time)\n');
    if (item.hasNote) {
      buffer.writeln('${item.note.trim()}\n');
    }
  }
  return buffer.toString().trimRight();
}
