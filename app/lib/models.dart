import 'dart:convert';

class EpisodeInfo {
  const EpisodeInfo({
    required this.id,
    required this.number,
    required this.title,
    required this.council,
    required this.topic,
    required this.jsonAsset,
    required this.contentStart,
    required this.contentEnd,
    required this.words,
    required this.alignable,
    required this.audioHint,
  });

  final String id;
  final String number;
  final String title;
  final String council;
  final String topic;
  final String jsonAsset;
  final double contentStart;
  final double contentEnd;
  final int words;
  final int alignable;
  final String audioHint;

  String get surahId => id.split('/').first;
  String get episodeNumber => id.split('/').last;

  String get shortTitle => topic.isEmpty ? title : topic;

  factory EpisodeInfo.fromJson(Map<String, dynamic> json) {
    return EpisodeInfo(
      id: json['id'] as String,
      number: json['number'] as String,
      title: json['title'] as String,
      council: json['council'] as String? ?? '',
      topic: json['topic'] as String? ?? '',
      jsonAsset: json['json'] as String,
      contentStart: (json['content_start'] as num).toDouble(),
      contentEnd: (json['content_end'] as num).toDouble(),
      words: json['words'] as int,
      alignable: json['alignable'] as int,
      audioHint: json['audio_hint'] as String? ?? '',
    );
  }
}

class SurahInfo {
  const SurahInfo({
    required this.id,
    required this.title,
    required this.episodes,
  });

  final String id;
  final String title;
  final List<EpisodeInfo> episodes;

  factory SurahInfo.fromJson(Map<String, dynamic> json) {
    return SurahInfo(
      id: json['id'] as String,
      title: json['title'] as String,
      episodes: (json['episodes'] as List<dynamic>)
          .map((item) => EpisodeInfo.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }
}

class Catalog {
  const Catalog({required this.surahs});

  final List<SurahInfo> surahs;

  List<EpisodeInfo> get episodes =>
      surahs.expand((surah) => surah.episodes).toList();

  factory Catalog.fromJson(Map<String, dynamic> json) {
    return Catalog(
      surahs: (json['surahs'] as List<dynamic>)
          .map((item) => SurahInfo.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }

  static Catalog parse(String source) =>
      Catalog.fromJson(jsonDecode(source) as Map<String, dynamic>);
}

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

  /// Last alignable word that starts at or before [seconds].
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

String formatDuration(double seconds) {
  final total = seconds.round().clamp(0, 1 << 31);
  final hours = total ~/ 3600;
  final minutes = (total % 3600) ~/ 60;
  final secs = total % 60;
  if (hours > 0) {
    return '$hours:${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }
  return '$minutes:${secs.toString().padLeft(2, '0')}';
}
