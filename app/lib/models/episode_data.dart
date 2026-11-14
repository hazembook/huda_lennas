import 'dart:convert';

class WordTiming {
  const WordTiming({
    required this.text,
    required this.start,
    required this.end,
    required this.alignable,
  });

  final String text;
  final double start;
  final double end;
  final bool alignable;

  factory WordTiming.fromJson(Map<String, dynamic> json) {
    return WordTiming(
      text: json['text'] as String,
      start: (json['start'] as num).toDouble(),
      end: (json['end'] as num).toDouble(),
      alignable: json['alignable'] as bool? ?? true,
    );
  }
}

class ParagraphRange {
  const ParagraphRange({
    required this.type,
    required this.start,
    required this.end,
  });

  final String type;
  final int start;
  final int end;

  factory ParagraphRange.fromJson(Map<String, dynamic> json) {
    return ParagraphRange(
      type: json['type'] as String? ?? 'p',
      start: json['start'] as int,
      end: json['end'] as int,
    );
  }
}

class EpisodeData {
  const EpisodeData({
    required this.title,
    required this.contentStart,
    required this.contentEnd,
    required this.words,
    required this.paragraphs,
  });

  final String title;
  final double contentStart;
  final double contentEnd;
  final List<WordTiming> words;
  final List<ParagraphRange> paragraphs;

  factory EpisodeData.fromJson(Map<String, dynamic> json) {
    return EpisodeData(
      title: json['title'] as String,
      contentStart: (json['content_start'] as num).toDouble(),
      contentEnd: (json['content_end'] as num).toDouble(),
      words: (json['words'] as List<dynamic>)
          .map((item) => WordTiming.fromJson(item as Map<String, dynamic>))
          .toList(),
      paragraphs: (json['paragraphs'] as List<dynamic>)
          .map((item) => ParagraphRange.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }

  static EpisodeData parse(String source) =>
      EpisodeData.fromJson(jsonDecode(source) as Map<String, dynamic>);

  int wordIndexAt(double seconds) {
    var low = 0;
    var high = words.length - 1;
    var result = -1;
    while (low <= high) {
      final mid = (low + high) >> 1;
      if (words[mid].start <= seconds) {
        result = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    while (result >= 0 && !words[result].alignable) {
      result -= 1;
    }
    return result;
  }

  int paragraphIndexForWord(int wordIndex) {
    for (var i = 0; i < paragraphs.length; i++) {
      if (wordIndex >= paragraphs[i].start && wordIndex < paragraphs[i].end) {
        return i;
      }
    }
    return 0;
  }
}
