import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MethodChannel, rootBundle;

import 'core/app_scope.dart';
import 'core/palette.dart';
import 'l10n/app_localizations.dart';
import 'services/audio_handler.dart';
import 'state/annotation_controller.dart';
import 'state/library_controller.dart';
import 'state/playback_controller.dart';
import 'state/update_controller.dart';
import 'ui/home/home_page.dart';

const _mediaChannel = MethodChannel('com.huda.reader/media');

Future<void> _recordDartCrash(Object error, StackTrace stack) async {
  try {
    await _mediaChannel.invokeMethod<void>('saveCrash', {
      'text': '$error\n$stack',
    });
  } catch (_) {}
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    unawaited(
      _recordDartCrash(details.exception, details.stack ?? StackTrace.current),
    );
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    unawaited(_recordDartCrash(error, stack));
    return false;
  };

  final strings = lookupAppLocalizations(const Locale('ar'));
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Amiri'], text);
  });

  final handler = await initAudioService(strings.notificationChannelName);
  final library = LibraryController()..init();
  final annotations = AnnotationController()..init();
  final playback = PlaybackController(
    handler: handler,
    appName: strings.appName,
    artistName: strings.artistName,
  );
  await playback.loadSettings();
  final updates = UpdateController();
  unawaited(updates.autoCheck());

  runApp(
    HudaApp(
      library: library,
      playback: playback,
      annotations: annotations,
      updates: updates,
    ),
  );
}

class HudaApp extends StatelessWidget {
  const HudaApp({
    super.key,
    required this.library,
    required this.playback,
    required this.annotations,
    required this.updates,
  });

  final LibraryController library;
  final PlaybackController playback;
  final AnnotationController annotations;
  final UpdateController updates;

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: Brightness.light,
      surface: paper,
    );

    return AppScope(
      library: library,
      playback: playback,
      annotations: annotations,
      updates: updates,
      child: MaterialApp(
        onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: scheme,
          scaffoldBackgroundColor: paper,
          fontFamily: 'Amiri',
          appBarTheme: const AppBarTheme(
            backgroundColor: paper,
            foregroundColor: ink,
            elevation: 0,
            scrolledUnderElevation: 0,
            centerTitle: false,
          ),
          cardTheme: CardThemeData(
            color: paperSoft,
            elevation: 0,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: line),
            ),
          ),
          snackBarTheme: const SnackBarThemeData(
            backgroundColor: accentDark,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(10)),
            ),
            contentTextStyle: TextStyle(fontFamily: 'Amiri', fontSize: 15),
          ),
        ),
        builder: (context, child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
        home: const HomePage(),
      ),
    );
  }
}
