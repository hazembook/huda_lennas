import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('ar')];

  /// Application title.
  ///
  /// In ar, this message translates to:
  /// **'هُدًى لِّلنَّاسِ — القراءة الصوتية'**
  String get appTitle;

  /// Short application name.
  ///
  /// In ar, this message translates to:
  /// **'هُدًى لِّلنَّاسِ'**
  String get appName;

  /// Subtitle under the application name.
  ///
  /// In ar, this message translates to:
  /// **'القراءة الصوتية'**
  String get appSubtitle;

  /// Android media notification channel name.
  ///
  /// In ar, this message translates to:
  /// **'تشغيل الصوت'**
  String get notificationChannelName;

  /// Author name shown in the media notification.
  ///
  /// In ar, this message translates to:
  /// **'د. أحمد عبد المنعم'**
  String get artistName;

  /// Tooltip for the import button.
  ///
  /// In ar, this message translates to:
  /// **'استيراد الصوت'**
  String get importAudioTooltip;

  /// Tooltip for the about button.
  ///
  /// In ar, this message translates to:
  /// **'حول التطبيق'**
  String get aboutTooltip;

  /// Title of the about dialog.
  ///
  /// In ar, this message translates to:
  /// **'حول التطبيق'**
  String get aboutTitle;

  /// Description shown in the about dialog.
  ///
  /// In ar, this message translates to:
  /// **'قارئ صوتي ومُدوِّن فوائد لمجالس كتاب «هُدًى لِّلنَّاسِ». النص والتوقيتات مضمّنة في التطبيق، ويمكنك تحميل الصوتيات أو ربط مجلد محلي لحفظ الصوتيات والملاحظات في المسار الذي تختاره دون تتبع أو رفع بيانات لأي خادم.'**
  String get aboutBody;

  /// Button that opens the bundled font licenses.
  ///
  /// In ar, this message translates to:
  /// **'تراخيص الخطوط'**
  String get fontLicenses;

  /// No description provided for @loadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تحميل بيانات الكتاب.\n{error}'**
  String loadFailed(String error);

  /// No description provided for @retry.
  ///
  /// In ar, this message translates to:
  /// **'إعادة المحاولة'**
  String get retry;

  /// No description provided for @noData.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد بيانات.'**
  String get noData;

  /// No description provided for @episodeCount.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, one{مجلس واحد} other{{count} مجالس}}'**
  String episodeCount(int count);

  /// No description provided for @introTitle.
  ///
  /// In ar, this message translates to:
  /// **'استمع وتابع الكلمات'**
  String get introTitle;

  /// No description provided for @introBody.
  ///
  /// In ar, this message translates to:
  /// **'التطبيق يعمل دون إنترنت. استورد ملفات الصوت من جهازك مرة واحدة، ثم اضغط على أي كلمة للانتقال إلى موضعها في التسجيل. المستورد: {ready} من {total} مجالس.'**
  String introBody(int ready, int total);

  /// No description provided for @statusReady.
  ///
  /// In ar, this message translates to:
  /// **'جاهز للاستماع'**
  String get statusReady;

  /// No description provided for @statusNeedsAudio.
  ///
  /// In ar, this message translates to:
  /// **'يحتاج ملف صوت'**
  String get statusNeedsAudio;

  /// No description provided for @wordsCount.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, one{كلمة واحدة} other{{count} كلمة}}'**
  String wordsCount(int count);

  /// No description provided for @footerNote.
  ///
  /// In ar, this message translates to:
  /// **'التوقيتات مولّدة من الترجمة العربية التلقائية على يوتيوب، وقد تنحرف بعشرات الأجزاء من الثانية. النص المعروض هو التفريغ الأصلي، وتُحفظ ملفاتك وملاحظاتك محلياً في المسار الذي تختاره.'**
  String get footerNote;

  /// No description provided for @readFilesFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر قراءة الملفات المختارة.'**
  String get readFilesFailed;

  /// No description provided for @assignDialogTitle.
  ///
  /// In ar, this message translates to:
  /// **'توزيع الملفات على المجالس'**
  String get assignDialogTitle;

  /// No description provided for @assignDialogBody.
  ///
  /// In ar, this message translates to:
  /// **'لم نتعرف على بعض الملفات تلقائياً. اختر المجلس المناسب لكل ملف، أو تجاهله.'**
  String get assignDialogBody;

  /// Warning under a file whose name matches a different episode.
  ///
  /// In ar, this message translates to:
  /// **'اسم الملف يطابق {council}.'**
  String assignMismatch(String council);

  /// Title of the dialog shown when a filename conflicts with the chosen episode.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد ربط الملف'**
  String get assignConflictTitle;

  /// No description provided for @assignConflictBody.
  ///
  /// In ar, this message translates to:
  /// **'اسم الملف «{file}» يطابق {suggested}، لكنك فتحت {chosen}. هل تريد استيراده لهذا المجلس؟'**
  String assignConflictBody(String file, String suggested, String chosen);

  /// No description provided for @durationMismatchTitle.
  ///
  /// In ar, this message translates to:
  /// **'تحقق من ملف الصوت'**
  String get durationMismatchTitle;

  /// No description provided for @durationMismatchNameConflict.
  ///
  /// In ar, this message translates to:
  /// **'اسم الملف «{file}» يطابق {suggested}.'**
  String durationMismatchNameConflict(String file, String suggested);

  /// No description provided for @durationMismatchLength.
  ///
  /// In ar, this message translates to:
  /// **'مدة الملف {actual} تختلف عن المدة المتوقعة لـ{chosen} ({expected}).'**
  String durationMismatchLength(String actual, String chosen, String expected);

  /// No description provided for @durationMismatchMatch.
  ///
  /// In ar, this message translates to:
  /// **'هذه المدة تطابق {suggested}.'**
  String durationMismatchMatch(String suggested);

  /// No description provided for @switchToEpisode.
  ///
  /// In ar, this message translates to:
  /// **'الربط بـ{council}'**
  String switchToEpisode(String council);

  /// No description provided for @importAnyway.
  ///
  /// In ar, this message translates to:
  /// **'استيراد رغم الاختلاف'**
  String get importAnyway;

  /// No description provided for @ignoreFile.
  ///
  /// In ar, this message translates to:
  /// **'تجاهل هذا الملف'**
  String get ignoreFile;

  /// No description provided for @cancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get cancel;

  /// No description provided for @import.
  ///
  /// In ar, this message translates to:
  /// **'استيراد'**
  String get import;

  /// No description provided for @importing.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ استيراد الصوت...'**
  String get importing;

  /// No description provided for @importFailed.
  ///
  /// In ar, this message translates to:
  /// **'فشل الاستيراد: {error}'**
  String importFailed(String error);

  /// No description provided for @importNone.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم استيراد أي ملف.'**
  String get importNone;

  /// No description provided for @importSuccess.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, one{تم استيراد ملف واحد بنجاح.} other{تم استيراد {count} ملفات بنجاح.}}'**
  String importSuccess(int count);

  /// No description provided for @importWarningsTitle.
  ///
  /// In ar, this message translates to:
  /// **'تنبيهات الاستيراد'**
  String get importWarningsTitle;

  /// No description provided for @ok.
  ///
  /// In ar, this message translates to:
  /// **'حسناً'**
  String get ok;

  /// No description provided for @noAudioTitle.
  ///
  /// In ar, this message translates to:
  /// **'{council} — بلا صوت'**
  String noAudioTitle(String council);

  /// No description provided for @noAudioBody.
  ///
  /// In ar, this message translates to:
  /// **'لم يتم استيراد ملف صوت لهذا المجلس بعد. اختر ملفاً من جهازك ليبدأ التشغيل.'**
  String get noAudioBody;

  /// No description provided for @chooseFile.
  ///
  /// In ar, this message translates to:
  /// **'اختيار ملف'**
  String get chooseFile;

  /// No description provided for @replaceAudio.
  ///
  /// In ar, this message translates to:
  /// **'استبدال ملف الصوت'**
  String get replaceAudio;

  /// No description provided for @importEpisodeAudio.
  ///
  /// In ar, this message translates to:
  /// **'استيراد ملف الصوت'**
  String get importEpisodeAudio;

  /// No description provided for @deleteAudio.
  ///
  /// In ar, this message translates to:
  /// **'حذف الصوت من الجهاز'**
  String get deleteAudio;

  /// No description provided for @deleteAudioTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف ملف الصوت؟'**
  String get deleteAudioTitle;

  /// No description provided for @deleteAudioBody.
  ///
  /// In ar, this message translates to:
  /// **'سيُحذف الملف من مساحة التطبيق. يمكنك استيراده مرة أخرى في أي وقت.'**
  String get deleteAudioBody;

  /// No description provided for @delete.
  ///
  /// In ar, this message translates to:
  /// **'حذف'**
  String get delete;

  /// No description provided for @warningUnreadable.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر قراءة الملف: {name}'**
  String warningUnreadable(String name);

  /// No description provided for @warningNoMatch.
  ///
  /// In ar, this message translates to:
  /// **'لم يُطابق أي مجلس: {name}'**
  String warningNoMatch(String name);

  /// No description provided for @warningDuplicate.
  ///
  /// In ar, this message translates to:
  /// **'أكثر من ملف للمجلس {number}: {name}'**
  String warningDuplicate(String number, String name);

  /// No description provided for @warningShortAudio.
  ///
  /// In ar, this message translates to:
  /// **'صوت {number} أقصر من التوقيتات ({actual} مقابل {expected})'**
  String warningShortAudio(String number, String actual, String expected);

  /// Warning when the imported audio is much longer than the timing data.
  ///
  /// In ar, this message translates to:
  /// **'صوت {number} أطول من التوقيتات بكثير ({actual} مقابل {expected}). تأكد أنه يخص هذا المجلس.'**
  String warningLongAudio(String number, String actual, String expected);

  /// No description provided for @warningImportFailed.
  ///
  /// In ar, this message translates to:
  /// **'فشل استيراد {name}: {error}'**
  String warningImportFailed(String name, String error);

  /// No description provided for @followDisable.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف متابعة الكلمة'**
  String get followDisable;

  /// No description provided for @followEnable.
  ///
  /// In ar, this message translates to:
  /// **'متابعة الكلمة'**
  String get followEnable;

  /// Shown when scrolling pauses auto-follow.
  ///
  /// In ar, this message translates to:
  /// **'أُوقفت متابعة الكلمة أثناء التمرير.'**
  String get followPaused;

  /// No description provided for @openFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر فتح المجلس.'**
  String get openFailed;

  /// No description provided for @back.
  ///
  /// In ar, this message translates to:
  /// **'رجوع'**
  String get back;

  /// No description provided for @tapWordHint.
  ///
  /// In ar, this message translates to:
  /// **'اضغط على أي كلمة للانتقال إلى موضعها في التسجيل.'**
  String get tapWordHint;

  /// No description provided for @speedTooltip.
  ///
  /// In ar, this message translates to:
  /// **'سرعة التشغيل'**
  String get speedTooltip;

  /// No description provided for @rewind10.
  ///
  /// In ar, this message translates to:
  /// **'تأخير 10 ثوان'**
  String get rewind10;

  /// No description provided for @play.
  ///
  /// In ar, this message translates to:
  /// **'تشغيل'**
  String get play;

  /// No description provided for @pause.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف مؤقت'**
  String get pause;

  /// No description provided for @forward10.
  ///
  /// In ar, this message translates to:
  /// **'تقديم 10 ثوان'**
  String get forward10;

  /// Shown when the user denies the notification permission.
  ///
  /// In ar, this message translates to:
  /// **'لن تظهر أزرار التشغيل في شريط الإشعارات دون إذن الإشعارات.'**
  String get notificationsDenied;

  /// Button that opens the system settings for the app.
  ///
  /// In ar, this message translates to:
  /// **'الإعدادات'**
  String get openSettings;

  /// No description provided for @audioFolderTitle.
  ///
  /// In ar, this message translates to:
  /// **'مجلد التخزين'**
  String get audioFolderTitle;

  /// No description provided for @audioFolderUnset.
  ///
  /// In ar, this message translates to:
  /// **'لم يُحدّد مجلد بعد. اختر مجلد الصوتيات مرة واحدة ليقرأ التطبيق الملفات منه تلقائياً.'**
  String get audioFolderUnset;

  /// No description provided for @chooseFolder.
  ///
  /// In ar, this message translates to:
  /// **'اختيار مجلد'**
  String get chooseFolder;

  /// No description provided for @changeFolder.
  ///
  /// In ar, this message translates to:
  /// **'تغيير المجلد'**
  String get changeFolder;

  /// No description provided for @rescanFolder.
  ///
  /// In ar, this message translates to:
  /// **'إعادة فحص المجلد'**
  String get rescanFolder;

  /// No description provided for @clearFolder.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء ربط المجلد'**
  String get clearFolder;

  /// No description provided for @folderMatchedCount.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, zero{لم يُعثر على ملفات مطابقة في هذا المجلد.} one{تم ربط مجلس واحد من المجلد.} other{تم ربط {count} مجالس من المجلد.}}'**
  String folderMatchedCount(int count);

  /// No description provided for @sourceFromFolder.
  ///
  /// In ar, this message translates to:
  /// **'مقروء من مجلد الصوتيات'**
  String get sourceFromFolder;

  /// No description provided for @settingsTitle.
  ///
  /// In ar, this message translates to:
  /// **'الإعدادات'**
  String get settingsTitle;

  /// No description provided for @settingsAudioSection.
  ///
  /// In ar, this message translates to:
  /// **'الصوتيات'**
  String get settingsAudioSection;

  /// No description provided for @settingsReaderSection.
  ///
  /// In ar, this message translates to:
  /// **'القراءة'**
  String get settingsReaderSection;

  /// No description provided for @settingsAboutSection.
  ///
  /// In ar, this message translates to:
  /// **'حول التطبيق'**
  String get settingsAboutSection;

  /// No description provided for @importAudioSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'اختيار ملف واحد أو عدة ملفات صوتية يدوياً'**
  String get importAudioSubtitle;

  /// No description provided for @clearInternalAudio.
  ///
  /// In ar, this message translates to:
  /// **'إزالة النسخ المستوردة داخلياً'**
  String get clearInternalAudio;

  /// No description provided for @clearInternalAudioSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'توجد {count, plural, one{نسخة واحدة} other{{count} نسخ}} داخل مساحة التطبيق'**
  String clearInternalAudioSubtitle(int count);

  /// No description provided for @clearInternalAudioConfirm.
  ///
  /// In ar, this message translates to:
  /// **'سيُحذف الصوت المنسوخ داخل التطبيق. ستبقى ملفات مجلد الصوتيات الخارجي كما هي.'**
  String get clearInternalAudioConfirm;

  /// No description provided for @clearedInternalAudio.
  ///
  /// In ar, this message translates to:
  /// **'تمت إزالة النسخ الداخلية.'**
  String get clearedInternalAudio;

  /// No description provided for @readerFontSize.
  ///
  /// In ar, this message translates to:
  /// **'حجم خط النص'**
  String get readerFontSize;

  /// No description provided for @readerFontPreview.
  ///
  /// In ar, this message translates to:
  /// **'﴿سَبَّحَ لِلَّهِ مَا فِي السَّمَاوَاتِ وَالْأَرْضِ﴾'**
  String get readerFontPreview;

  /// No description provided for @notesTitle.
  ///
  /// In ar, this message translates to:
  /// **'الفوائد والملاحظات'**
  String get notesTitle;

  /// No description provided for @episodeNotesTitle.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظات المجلس'**
  String get episodeNotesTitle;

  /// No description provided for @selectSentence.
  ///
  /// In ar, this message translates to:
  /// **'الجملة'**
  String get selectSentence;

  /// No description provided for @selectParagraph.
  ///
  /// In ar, this message translates to:
  /// **'الفقرة'**
  String get selectParagraph;

  /// No description provided for @addNote.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظة'**
  String get addNote;

  /// No description provided for @editNote.
  ///
  /// In ar, this message translates to:
  /// **'تعديل الملاحظة'**
  String get editNote;

  /// No description provided for @noteHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب فائدتك أو خاطرتك هنا...'**
  String get noteHint;

  /// No description provided for @save.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get save;

  /// No description provided for @copyText.
  ///
  /// In ar, this message translates to:
  /// **'نسخ'**
  String get copyText;

  /// No description provided for @copiedText.
  ///
  /// In ar, this message translates to:
  /// **'تم نسخ النص.'**
  String get copiedText;

  /// No description provided for @listenHere.
  ///
  /// In ar, this message translates to:
  /// **'استماع'**
  String get listenHere;

  /// No description provided for @highlightSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ التمييز.'**
  String get highlightSaved;

  /// No description provided for @noteSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ الملاحظة.'**
  String get noteSaved;

  /// No description provided for @noteDeleted.
  ///
  /// In ar, this message translates to:
  /// **'تم حذف الملاحظة.'**
  String get noteDeleted;

  /// No description provided for @removeHighlight.
  ///
  /// In ar, this message translates to:
  /// **'إزالة التمييز'**
  String get removeHighlight;

  /// No description provided for @noNotesYet.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد تمييزات أو ملاحظات بعد.\nاضغط مطولاً على أي كلمة أثناء القراءة لتمييزها أو تدوين فائدة.'**
  String get noNotesYet;

  /// No description provided for @searchNotesHint.
  ///
  /// In ar, this message translates to:
  /// **'ابحث في الملاحظات والنصوص...'**
  String get searchNotesHint;

  /// No description provided for @exportMarkdown.
  ///
  /// In ar, this message translates to:
  /// **'نسخ الكل (Markdown)'**
  String get exportMarkdown;

  /// No description provided for @exportedNotes.
  ///
  /// In ar, this message translates to:
  /// **'تم نسخ جميع الفوائد إلى الحافظة.'**
  String get exportedNotes;

  /// No description provided for @audioMissingForNote.
  ///
  /// In ar, this message translates to:
  /// **'استورد أو اربط ملف صوت هذا المجلس أولاً لفتحه.'**
  String get audioMissingForNote;

  /// No description provided for @settingsNotesSection.
  ///
  /// In ar, this message translates to:
  /// **'الملاحظات والنسخ الاحتياطي'**
  String get settingsNotesSection;

  /// No description provided for @notesFolderTitle.
  ///
  /// In ar, this message translates to:
  /// **'مجلد الملاحظات'**
  String get notesFolderTitle;

  /// No description provided for @notesFolderUnset.
  ///
  /// In ar, this message translates to:
  /// **'لم يُحدّد مجلد للملاحظات بعد. اختر مجلداً لحفظ ملاحظاتك تلقائياً بصيغتي JSON وMarkdown واستعادتها عند التثبيت الجديد.'**
  String get notesFolderUnset;

  /// No description provided for @notesFolderSynced.
  ///
  /// In ar, this message translates to:
  /// **'تمت مزامنة الملاحظات ({count}).'**
  String notesFolderSynced(int count);

  /// No description provided for @syncNow.
  ///
  /// In ar, this message translates to:
  /// **'مزامنة الآن'**
  String get syncNow;

  /// No description provided for @share.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة'**
  String get share;

  /// No description provided for @lineHeightLabel.
  ///
  /// In ar, this message translates to:
  /// **'تباعد الأسطر'**
  String get lineHeightLabel;

  /// No description provided for @defaultSpeedLabel.
  ///
  /// In ar, this message translates to:
  /// **'سرعة التشغيل الافتراضية'**
  String get defaultSpeedLabel;

  /// No description provided for @pauseOnSelectLabel.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف الصوت عند تحديد النص'**
  String get pauseOnSelectLabel;

  /// No description provided for @pauseOnSelectSub.
  ///
  /// In ar, this message translates to:
  /// **'يوقف القراءة مؤقتاً أثناء تحديد كلمة أو جملة ثم يستأنفها'**
  String get pauseOnSelectSub;

  /// No description provided for @pauseOnNoteLabel.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف الصوت عند كتابة ملاحظة'**
  String get pauseOnNoteLabel;

  /// No description provided for @pauseOnNoteSub.
  ///
  /// In ar, this message translates to:
  /// **'يوقف القراءة تلقائياً أثناء فتح نافذة التدوين'**
  String get pauseOnNoteSub;

  /// No description provided for @filterAll.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get filterAll;

  /// No description provided for @filterWithNotes.
  ///
  /// In ar, this message translates to:
  /// **'بملاحظات فقط'**
  String get filterWithNotes;

  /// No description provided for @settingsStorageSection.
  ///
  /// In ar, this message translates to:
  /// **'التخزين والصوتيات'**
  String get settingsStorageSection;

  /// No description provided for @storageFolderUnset.
  ///
  /// In ar, this message translates to:
  /// **'اختر مجلداً على جهازك ليحفظ التطبيق فيه الملاحظات (notes) والتنزيلات (downloads) والملفات المحلية (local).'**
  String get storageFolderUnset;

  /// No description provided for @chooseSubdirTitle.
  ///
  /// In ar, this message translates to:
  /// **'مسار مجلد التطبيق'**
  String get chooseSubdirTitle;

  /// No description provided for @chooseSubdirBody.
  ///
  /// In ar, this message translates to:
  /// **'تم اختيار «{path}».\nهل تريد إنشاء مجلد «هدى_للناس» بداخله أم استخدام هذا المجلد مباشرة؟'**
  String chooseSubdirBody(String path);

  /// No description provided for @createAppSubdir.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء مجلد «هدى_للناس»'**
  String get createAppSubdir;

  /// No description provided for @useFolderDirectly.
  ///
  /// In ar, this message translates to:
  /// **'استخدام المجلد مباشرة'**
  String get useFolderDirectly;

  /// No description provided for @downloadAudio.
  ///
  /// In ar, this message translates to:
  /// **'تحميل الصوت'**
  String get downloadAudio;

  /// No description provided for @downloadAll.
  ///
  /// In ar, this message translates to:
  /// **'تحميل الكل'**
  String get downloadAll;

  /// No description provided for @downloadingStatus.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التحميل...'**
  String get downloadingStatus;

  /// No description provided for @downloadSuccess.
  ///
  /// In ar, this message translates to:
  /// **'تم تحميل صوت {council}.'**
  String downloadSuccess(String council);

  /// No description provided for @downloadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر التحميل: {error}'**
  String downloadFailed(String error);

  /// No description provided for @updateSectionTitle.
  ///
  /// In ar, this message translates to:
  /// **'تحديثات التطبيق'**
  String get updateSectionTitle;

  /// No description provided for @updateCurrentVersion.
  ///
  /// In ar, this message translates to:
  /// **'الإصدار الحالي: {version}'**
  String updateCurrentVersion(String version);

  /// No description provided for @updateCheck.
  ///
  /// In ar, this message translates to:
  /// **'التحقق من التحديثات'**
  String get updateCheck;

  /// No description provided for @updateChecking.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التحقق من التحديثات...'**
  String get updateChecking;

  /// No description provided for @updateIdleHint.
  ///
  /// In ar, this message translates to:
  /// **'تحقق من وجود إصدار جديد للتطبيق.'**
  String get updateIdleHint;

  /// No description provided for @updateUpToDate.
  ///
  /// In ar, this message translates to:
  /// **'أنت تستخدم أحدث إصدار.'**
  String get updateUpToDate;

  /// No description provided for @updateAvailableTitle.
  ///
  /// In ar, this message translates to:
  /// **'تحديث متاح'**
  String get updateAvailableTitle;

  /// No description provided for @updateAvailableBody.
  ///
  /// In ar, this message translates to:
  /// **'الإصدار {version} متاح الآن.'**
  String updateAvailableBody(String version);

  /// No description provided for @updateNotes.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظات الإصدار'**
  String get updateNotes;

  /// No description provided for @updateDownload.
  ///
  /// In ar, this message translates to:
  /// **'تنزيل التحديث'**
  String get updateDownload;

  /// No description provided for @updateDownloading.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ تنزيل التحديث...'**
  String get updateDownloading;

  /// No description provided for @updatePercent.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ التنزيل... {percent}%'**
  String updatePercent(int percent);

  /// No description provided for @updateReady.
  ///
  /// In ar, this message translates to:
  /// **'تم تنزيل التحديث. اضغط على «تثبيت التحديث» لإكمال التثبيت.'**
  String get updateReady;

  /// No description provided for @updateInstall.
  ///
  /// In ar, this message translates to:
  /// **'تثبيت التحديث'**
  String get updateInstall;

  /// No description provided for @updateInstallStarted.
  ///
  /// In ar, this message translates to:
  /// **'أكمل التثبيت من نافذة أندرويد. سيُغلق التطبيق بعد التثبيت؛ أعد فتحه لاستخدام الإصدار الجديد.'**
  String get updateInstallStarted;

  /// No description provided for @updateDownloadingTitle.
  ///
  /// In ar, this message translates to:
  /// **'جارٍ تنزيل التحديث'**
  String get updateDownloadingTitle;

  /// No description provided for @updateReadyTitle.
  ///
  /// In ar, this message translates to:
  /// **'جاهز للتثبيت'**
  String get updateReadyTitle;

  /// No description provided for @updateErrorTitle.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر إكمال التحديث'**
  String get updateErrorTitle;

  /// No description provided for @updateVersionTransition.
  ///
  /// In ar, this message translates to:
  /// **'{current} → {latest}'**
  String updateVersionTransition(String current, String latest);

  /// No description provided for @updateDownloadHint.
  ///
  /// In ar, this message translates to:
  /// **'يتم تنزيل {size} من GitHub، ثم يطلب منك أندرويد تثبيته.'**
  String updateDownloadHint(String size);

  /// No description provided for @updateMegabytes.
  ///
  /// In ar, this message translates to:
  /// **'{value} ميجابايت'**
  String updateMegabytes(String value);

  /// No description provided for @updateKilobytes.
  ///
  /// In ar, this message translates to:
  /// **'{value} كيلوبايت'**
  String updateKilobytes(String value);

  /// No description provided for @updateProgressBytes.
  ///
  /// In ar, this message translates to:
  /// **'{downloaded} من {total}'**
  String updateProgressBytes(String downloaded, String total);

  /// No description provided for @updateSpeed.
  ///
  /// In ar, this message translates to:
  /// **'{speed} في الثانية'**
  String updateSpeed(String speed);

  /// No description provided for @updateVerified.
  ///
  /// In ar, this message translates to:
  /// **'تم التحقق'**
  String get updateVerified;

  /// No description provided for @updateInThisUpdate.
  ///
  /// In ar, this message translates to:
  /// **'في هذا التحديث'**
  String get updateInThisUpdate;

  /// No description provided for @updateHideNotes.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء ملاحظات الإصدار'**
  String get updateHideNotes;

  /// No description provided for @updateShowNotes.
  ///
  /// In ar, this message translates to:
  /// **'إظهار ملاحظات الإصدار'**
  String get updateShowNotes;

  /// No description provided for @updateCloseToInstallHint.
  ///
  /// In ar, this message translates to:
  /// **'بعد التثبيت سيُغلق أندرويد التطبيق تلقائيًا. أعد فتحه لاستخدام الإصدار الجديد.'**
  String get updateCloseToInstallHint;

  /// No description provided for @updateHide.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء'**
  String get updateHide;

  /// No description provided for @updatePermissionRequired.
  ///
  /// In ar, this message translates to:
  /// **'يحتاج التطبيق إلى إذن تثبيت التطبيقات من هذا المصدر. افتح الإعدادات واسمح بذلك ثم أعد المحاولة.'**
  String get updatePermissionRequired;

  /// No description provided for @updatePermissionSettings.
  ///
  /// In ar, this message translates to:
  /// **'فتح الإعدادات'**
  String get updatePermissionSettings;

  /// No description provided for @updateOpenSettingsFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر فتح إعدادات التثبيت.'**
  String get updateOpenSettingsFailed;

  /// No description provided for @updateSkip.
  ///
  /// In ar, this message translates to:
  /// **'تخطي هذا الإصدار'**
  String get updateSkip;

  /// No description provided for @updateLater.
  ///
  /// In ar, this message translates to:
  /// **'لاحقاً'**
  String get updateLater;

  /// No description provided for @updateAction.
  ///
  /// In ar, this message translates to:
  /// **'تحديث'**
  String get updateAction;

  /// No description provided for @updateBannerTitle.
  ///
  /// In ar, this message translates to:
  /// **'تحديث متاح: {version}'**
  String updateBannerTitle(String version);

  /// No description provided for @updateBannerBody.
  ///
  /// In ar, this message translates to:
  /// **'اضغط لتنزيل الإصدار الجديد وتثبيته.'**
  String get updateBannerBody;

  /// No description provided for @updateNoApkForDevice.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد ملف تحديث مناسب لهذا الجهاز.'**
  String get updateNoApkForDevice;

  /// No description provided for @updateCheckFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر التحقق من التحديثات. تحقق من اتصالك بالإنترنت.'**
  String get updateCheckFailed;

  /// No description provided for @updateDownloadFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر تنزيل التحديث. حاول مرة أخرى.'**
  String get updateDownloadFailed;

  /// No description provided for @updateChecksumFailed.
  ///
  /// In ar, this message translates to:
  /// **'ملف التحديث غير مطابق. أعد المحاولة.'**
  String get updateChecksumFailed;

  /// No description provided for @updateInstallFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر بدء التثبيت.'**
  String get updateInstallFailed;

  /// No description provided for @updateVersionFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر قراءة إصدار التطبيق.'**
  String get updateVersionFailed;

  /// No description provided for @telegramChannelTitle.
  ///
  /// In ar, this message translates to:
  /// **'القناة الرسمية على تيليجرام'**
  String get telegramChannelTitle;

  /// No description provided for @telegramChannelHandle.
  ///
  /// In ar, this message translates to:
  /// **'@huda_lennas'**
  String get telegramChannelHandle;

  /// No description provided for @openLinkFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر فتح الرابط.'**
  String get openLinkFailed;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
