import 'package:flutter_test/flutter_test.dart';
import 'package:huda_reader/models/annotation.dart';
import 'package:huda_reader/models/catalog.dart';
import 'package:huda_reader/models/episode_data.dart';
import 'package:huda_reader/services/audio_store.dart';
import 'package:huda_reader/state/annotation_controller.dart';

const episodes = [
  EpisodeInfo(
    id: '57-alhadid/01',
    number: '01',
    title: 'المجلس الأول: تفسير صدر سورة الحديد (الآيات 1 – 11)',
    council: 'المجلس الأول',
    topic: 'تفسير صدر سورة الحديد',
    jsonAsset: 'assets/sync/57-alhadid/01.json',
    contentStart: 6.08,
    contentEnd: 2532.44,
    words: 5576,
    alignable: 5542,
    audioHint: '57-alhadid/01.m4a',
  ),
  EpisodeInfo(
    id: '57-alhadid/02',
    number: '02',
    title: 'المجلس الثاني: تفسير سورة الحديد (الآيات 10 – 19)',
    council: 'المجلس الثاني',
    topic: 'تفسير سورة الحديد',
    jsonAsset: 'assets/sync/57-alhadid/02.json',
    contentStart: 6.12,
    contentEnd: 1960.679,
    words: 4239,
    alignable: 4222,
    audioHint: '57-alhadid/02.m4a',
  ),
  EpisodeInfo(
    id: '57-alhadid/03',
    number: '03',
    title: 'المجلس الثالث: تفسير سورة الحديد (الآيات 20 – 29)',
    council: 'المجلس الثالث',
    topic: 'تفسير سورة الحديد',
    jsonAsset: 'assets/sync/57-alhadid/03.json',
    contentStart: 5.92,
    contentEnd: 2254.72,
    words: 4761,
    alignable: 4735,
    audioHint: '57-alhadid/03.m4a',
  ),
];

void main() {
  group('matchEpisodeByFilename', () {
    test('matches a plain episode number', () {
      expect(matchEpisodeByFilename('01.m4a', episodes)?.id, '57-alhadid/01');
      expect(matchEpisodeByFilename('2.mp3', episodes)?.id, '57-alhadid/02');
      expect(matchEpisodeByFilename('03.m4a', episodes)?.id, '57-alhadid/03');
    });

    test('matches Arabic-Indic digits', () {
      expect(matchEpisodeByFilename('٠١.m4a', episodes)?.id, '57-alhadid/01');
    });

    test('matches surah-prefixed names', () {
      expect(
        matchEpisodeByFilename('57-alhadid-02.m4a', episodes)?.id,
        '57-alhadid/02',
      );
    });

    test('matches Arabic council ordinals', () {
      expect(
        matchEpisodeByFilename('المجلس الثالث.m4a', episodes)?.id,
        '57-alhadid/03',
      );
    });

    test('ignores unrelated files', () {
      expect(matchEpisodeByFilename('lecture.m4a', episodes), isNull);
    });
    test(
      'disambiguates matching numbers across multiple surahs by folder name',
      () {
        const multiSurah = [
          ...episodes,
          EpisodeInfo(
            id: '58-almujadila/01',
            number: '01',
            title: 'المجلس الأول: تفسير سورة المجادلة',
            council: 'المجلس الأول',
            topic: 'تفسير سورة المجادلة',
            jsonAsset: 'assets/sync/58-almujadila/01.json',
            contentStart: 0,
            contentEnd: 1800,
            words: 3000,
            alignable: 2990,
            audioHint: '58-almujadila/01.m4a',
          ),
        ];
        expect(
          matchEpisodeByFilename('57-alhadid/01.m4a', multiSurah)?.id,
          '57-alhadid/01',
        );
        expect(
          matchEpisodeByFilename('58-almujadila/01.m4a', multiSurah)?.id,
          '58-almujadila/01',
        );
      },
    );
  });

  group('duration validation', () {
    test(
      'detects when 01 audio duration mismatches episode 03 and matches 01',
      () {
        const ep01Duration = 2535.0;
        expect(durationFitsEpisode(ep01Duration, episodes[2]), isFalse);
        expect(durationFitsEpisode(ep01Duration, episodes[0]), isTrue);
        expect(
          findEpisodeByDuration(
            ep01Duration,
            episodes,
            excludeId: '57-alhadid/03',
          )?.id,
          '57-alhadid/01',
        );
      },
    );
  });

  group('EpisodeData.wordIndexAt', () {
    final data = EpisodeData(
      title: 'test',
      contentStart: 0,
      contentEnd: 20,
      words: const [
        WordTiming(text: 'a', start: 10, end: 11, alignable: true),
        WordTiming(text: '۝', start: 11, end: 11.5, alignable: false),
        WordTiming(text: 'b', start: 12, end: 13, alignable: true),
      ],
      paragraphs: const [ParagraphRange(type: 'p', start: 0, end: 3)],
    );

    test('returns the last word at or before the timestamp', () {
      expect(data.wordIndexAt(9.9), -1);
      expect(data.wordIndexAt(10.0), 0);
      expect(data.wordIndexAt(11.2), 0);
      expect(data.wordIndexAt(12.0), 2);
      expect(data.wordIndexAt(30), 2);
    });

    test('skips non-alignable words when searching backwards', () {
      expect(data.wordIndexAt(11.8), 0);
    });
  });

  group('TextAnnotation', () {
    test('round-trips JSON and formats Markdown export', () {
      final item = TextAnnotation(
        id: '1',
        episodeId: '57-alhadid/01',
        episodeTitle: 'المجلس الأول: تفسير صدر سورة الحديد',
        startWord: 10,
        endWord: 14,
        paragraphIndex: 1,
        timestampSeconds: 125.0,
        excerpt: 'تأمل في سورة الحديد',
        colorIndex: 0,
        note: 'فائدة مهمة',
        updatedAt: DateTime.utc(2026, 11, 14),
      );
      final decoded = TextAnnotation.fromJson(item.toJson());
      expect(decoded.excerpt, item.excerpt);
      expect(decoded.note, item.note);
      expect(decoded.startWord, 10);

      final md = annotationsToMarkdown([decoded]);
      expect(md, contains('## سورة الحديد'));
      expect(md, contains('### المجلس الأول: تفسير صدر سورة الحديد'));
      expect(md, contains('**`2:05` · ملاحظة** *(أخضر)*'));
      expect(md, contains('> تأمل في سورة الحديد'));
      expect(md, contains('**الفائدة:** فائدة مهمة'));
    });
    test('merges local and backup annotations without duplicating ranges', () {
      final older = TextAnnotation(
        id: 'a',
        episodeId: '57-alhadid/01',
        episodeTitle: 'المجلس الأول',
        startWord: 5,
        endWord: 10,
        paragraphIndex: 1,
        timestampSeconds: 20.0,
        excerpt: 'نص',
        colorIndex: 0,
        note: 'قديمة',
        updatedAt: DateTime.utc(2026, 11, 13),
      );
      final newer = TextAnnotation(
        id: 'b',
        episodeId: '57-alhadid/01',
        episodeTitle: 'المجلس الأول',
        startWord: 5,
        endWord: 10,
        paragraphIndex: 1,
        timestampSeconds: 20.0,
        excerpt: 'نص',
        colorIndex: 1,
        note: 'محدثة',
        updatedAt: DateTime.utc(2026, 11, 14),
      );
      final merged = mergeAnnotations([older], [newer]);
      expect(merged.length, 1);
      expect(merged.first.note, 'محدثة');
    });
    test('builds separate Markdown file per surah', () {
      final item = TextAnnotation(
        id: '1',
        episodeId: '57-alhadid/01',
        episodeTitle: 'المجلس الأول: تفسير صدر سورة الحديد',
        startWord: 10,
        endWord: 14,
        paragraphIndex: 1,
        timestampSeconds: 125.0,
        excerpt: 'تأمل في سورة الحديد',
        colorIndex: 0,
        note: 'فائدة مهمة',
        updatedAt: DateTime.utc(2026, 11, 14),
      );
      final files = surahMarkdownFiles([item]);
      expect(files.keys, ['57-alhadid.md']);
      expect(
        files['57-alhadid.md'],
        contains('# سورة الحديد — فوائدي وملاحظاتي'),
      );
      expect(
        files['57-alhadid.md'],
        contains('## المجلس الأول: تفسير صدر سورة الحديد'),
      );
    });
  });
  group('EpisodeInfo audio_urls', () {
    test('parses audio_urls list when present', () {
      final info = EpisodeInfo.fromJson({
        'id': '57-alhadid/01',
        'number': '01',
        'title': 'المجلس الأول: تفسير صدر سورة الحديد',
        'json': 'assets/sync/57-alhadid/01.json',
        'content_start': 6.08,
        'content_end': 2532.44,
        'words': 5576,
        'alignable': 5542,
        'audio_urls': ['https://anchor.fm/example.mp3'],
      });
      expect(info.audioUrls, ['https://anchor.fm/example.mp3']);
      expect(info.canDownload, isTrue);
    });
  });
}
