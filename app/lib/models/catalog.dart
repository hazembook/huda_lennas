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
    this.audioUrls = const [],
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
  final List<String> audioUrls;

  String get surahId => id.split('/').first;
  String get episodeNumber => id.split('/').last;
  String get shortTitle => topic.isEmpty ? title : topic;
  bool get canDownload => audioUrls.isNotEmpty;

  factory EpisodeInfo.fromJson(Map<String, dynamic> json) {
    final rawUrls = json['audio_urls'] as List<dynamic>? ?? const [];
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
      audioUrls: rawUrls.map((e) => e as String).toList(),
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
