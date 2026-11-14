import 'package:flutter/widgets.dart';

import '../state/annotation_controller.dart';
import '../state/library_controller.dart';
import '../state/playback_controller.dart';

class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.library,
    required this.playback,
    required this.annotations,
    required super.child,
  });

  final LibraryController library;
  final PlaybackController playback;
  final AnnotationController annotations;

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope not found in widget tree');
    return scope!;
  }

  @override
  bool updateShouldNotify(covariant AppScope oldWidget) =>
      library != oldWidget.library ||
      playback != oldWidget.playback ||
      annotations != oldWidget.annotations;
}
