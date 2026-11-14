import 'package:flutter/foundation.dart';

import '../models/annotation.dart';
import '../services/annotation_store.dart';

class AnnotationController extends ChangeNotifier {
  AnnotationController({AnnotationStore? store})
    : _store = store ?? AnnotationStore();

  final AnnotationStore _store;
  final List<TextAnnotation> _items = [];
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
    loaded = true;
    notifyListeners();
  }

  Future<void> upsert(TextAnnotation item) async {
    await init();
    final index = _items.indexWhere((a) => a.id == item.id);
    if (index >= 0) {
      _items[index] = item;
    } else {
      _items.add(item);
    }
    await _store.saveAll(_items);
    notifyListeners();
  }

  Future<void> remove(String id) async {
    await init();
    _items.removeWhere((a) => a.id == id);
    await _store.saveAll(_items);
    notifyListeners();
  }

  String exportMarkdown() => annotationsToMarkdown(_items);
}
