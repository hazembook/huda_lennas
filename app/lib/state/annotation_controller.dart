import 'package:flutter/foundation.dart';

import '../models/annotation.dart';
import '../models/catalog.dart';
import '../services/annotation_store.dart';
import '../services/audio_store.dart';

List<TextAnnotation> mergeAnnotations(
  List<TextAnnotation> local,
  List<TextAnnotation> remote,
) {
  final byKey = <String, TextAnnotation>{};
  String keyFor(TextAnnotation a) =>
      '${a.episodeId}|${a.startWord}|${a.endWord}';

  for (final item in [...local, ...remote]) {
    final k = keyFor(item);
    final prev = byKey[k];
    if (prev == null || item.updatedAt.isAfter(prev.updatedAt)) {
      byKey[k] = item;
    }
  }
  return byKey.values.toList();
}

class AnnotationController extends ChangeNotifier {
  AnnotationController({AnnotationStore? store})
    : _store = store ?? AnnotationStore();

  final AnnotationStore _store;
  final List<TextAnnotation> _items = [];
  SafFolderInfo? notesFolder;
  bool loaded = false;

  List<TextAnnotation> get all {
    final copy = [..._items]
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return copy;
  }

  List<TextAnnotation> forEpisode(String episodeId) {
    final list = _items.where((a) => a.episodeId == episodeId).toList()
      ..sort((a, b) => a.startWord.compareTo(b.startWord));
    return list;
  }

  Future<void> init() async {
    if (loaded) return;
    _items
      ..clear()
      ..addAll(await _store.loadAll());
    notesFolder = await _store.getNotesFolder();
    if (_items.isEmpty && notesFolder != null) {
      final restored = await _store.readFolderBackup();
      if (restored.isNotEmpty) {
        _items.addAll(restored);
        await _store.saveAll(_items);
      }
    }
    loaded = true;
    notifyListeners();
  }

  Future<void> upsert(TextAnnotation item) async {
    await init();
    _items.removeWhere(
      (a) =>
          a.id != item.id &&
          a.episodeId == item.episodeId &&
          a.startWord == item.startWord &&
          a.endWord == item.endWord,
    );
    final index = _items.indexWhere((a) => a.id == item.id);
    if (index >= 0) {
      _items[index] = item;
    } else {
      _items.add(item);
    }
    await _store.saveAll(_items);
    if (notesFolder != null) {
      await _store.syncToFolder(_items);
    }
    notifyListeners();
  }

  Future<void> remove(String id) async {
    await init();
    _items.removeWhere((a) => a.id == id);
    await _store.saveAll(_items);
    if (notesFolder != null) {
      await _store.syncToFolder(_items);
    }
    notifyListeners();
  }

  Future<int?> pickNotesFolder() async {
    await init();
    final picked = await _store.pickNotesFolder();
    if (picked == null) return null;
    notesFolder = picked;
    final backup = await _store.readFolderBackup();
    final merged = mergeAnnotations(_items, backup);
    _items
      ..clear()
      ..addAll(merged);
    await _store.saveAll(_items);
    await _store.syncToFolder(_items);
    notifyListeners();
    return _items.length;
  }

  Future<bool> syncNow() async {
    await init();
    notesFolder = await _store.getNotesFolder();
    if (notesFolder == null) return false;
    final backup = await _store.readFolderBackup();
    final merged = mergeAnnotations(_items, backup);
    _items
      ..clear()
      ..addAll(merged);
    await _store.saveAll(_items);
    final ok = await _store.syncToFolder(_items);
    notifyListeners();
    return ok;
  }

  Future<void> clearNotesFolder() async {
    await _store.clearNotesFolder();
    notesFolder = null;
    notifyListeners();
  }

  String exportMarkdown() => annotationsToMarkdown(_items);

  Future<void> shareAll() async {
    if (_items.isEmpty) return;
    await _store.shareText(
      exportMarkdown(),
      subject: 'فوائدي وملاحظاتي — هُدًى لِّلنَّاسِ',
    );
  }

  Future<void> shareAnnotation(TextAnnotation item) async {
    final buffer = StringBuffer();
    if (item.episodeTitle.isNotEmpty) {
      buffer.writeln(item.episodeTitle);
    }
    buffer.writeln(
      '«${item.excerpt}» (${formatDuration(item.timestampSeconds)})',
    );
    if (item.hasNote) {
      buffer.writeln('\n${item.note.trim()}');
    }
    await _store.shareText(
      buffer.toString().trim(),
      subject: item.episodeTitle,
    );
  }
}
