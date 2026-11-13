import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:just_audio_background/just_audio_background.dart';

import 'home_page.dart';
import 'l10n/app_localizations.dart';
import 'palette.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final strings = lookupAppLocalizations(const Locale('ar'));
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Amiri'], text);
  });
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.huda.reader.audio',
    androidNotificationChannelName: strings.notificationChannelName,
    androidNotificationOngoing: true,
    androidStopForegroundOnPause: false,
  );
  runApp(const HudaApp());
}

class HudaApp extends StatelessWidget {
  const HudaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: Brightness.light,
      surface: paper,
    );

    return MaterialApp(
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
          contentTextStyle: TextStyle(fontFamily: 'Amiri', fontSize: 16),
        ),
      ),
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: const HomePage(),
    );
  }
}
