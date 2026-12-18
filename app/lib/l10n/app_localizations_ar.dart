// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'هُدًى لِّلنَّاسِ — القراءة الصوتية';

  @override
  String get appName => 'هُدًى لِّلنَّاسِ';

  @override
  String get appSubtitle => 'القراءة الصوتية';

  @override
  String get notificationChannelName => 'تشغيل الصوت';

  @override
  String get artistName => 'د. أحمد عبد المنعم';

  @override
  String get importAudioTooltip => 'استيراد الصوت';

  @override
  String get aboutTooltip => 'حول التطبيق';

  @override
  String get aboutTitle => 'حول التطبيق';

  @override
  String get aboutBody =>
      'قارئ صوتي ومُدوِّن فوائد لمجالس كتاب «هُدًى لِّلنَّاسِ». النص والتوقيتات مضمّنة في التطبيق، ويمكنك تحميل الصوتيات أو ربط مجلد محلي لحفظ الصوتيات والملاحظات في المسار الذي تختاره دون تتبع أو رفع بيانات لأي خادم.';

  @override
  String get fontLicenses => 'تراخيص الخطوط';

  @override
  String loadFailed(String error) {
    return 'تعذّر تحميل بيانات الكتاب.\n$error';
  }

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get noData => 'لا توجد بيانات.';

  @override
  String episodeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مجالس',
      one: 'مجلس واحد',
    );
    return '$_temp0';
  }

  @override
  String get introTitle => 'استمع وتابع الكلمات';

  @override
  String introBody(int ready, int total) {
    return 'التطبيق يعمل دون إنترنت. استورد ملفات الصوت من جهازك مرة واحدة، ثم اضغط على أي كلمة للانتقال إلى موضعها في التسجيل. المستورد: $ready من $total مجالس.';
  }

  @override
  String get statusReady => 'جاهز للاستماع';

  @override
  String get statusNeedsAudio => 'يحتاج ملف صوت';

  @override
  String wordsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count كلمة',
      one: 'كلمة واحدة',
    );
    return '$_temp0';
  }

  @override
  String get footerNote =>
      'التوقيتات مولّدة من الترجمة العربية التلقائية على يوتيوب، وقد تنحرف بعشرات الأجزاء من الثانية. النص المعروض هو التفريغ الأصلي، وتُحفظ ملفاتك وملاحظاتك محلياً في المسار الذي تختاره.';

  @override
  String get readFilesFailed => 'تعذّر قراءة الملفات المختارة.';

  @override
  String get assignDialogTitle => 'توزيع الملفات على المجالس';

  @override
  String get assignDialogBody =>
      'لم نتعرف على بعض الملفات تلقائياً. اختر المجلس المناسب لكل ملف، أو تجاهله.';

  @override
  String assignMismatch(String council) {
    return 'اسم الملف يطابق $council.';
  }

  @override
  String get assignConflictTitle => 'تأكيد ربط الملف';

  @override
  String assignConflictBody(String file, String suggested, String chosen) {
    return 'اسم الملف «$file» يطابق $suggested، لكنك فتحت $chosen. هل تريد استيراده لهذا المجلس؟';
  }

  @override
  String get durationMismatchTitle => 'تحقق من ملف الصوت';

  @override
  String durationMismatchNameConflict(String file, String suggested) {
    return 'اسم الملف «$file» يطابق $suggested.';
  }

  @override
  String durationMismatchLength(String actual, String chosen, String expected) {
    return 'مدة الملف $actual تختلف عن المدة المتوقعة لـ$chosen ($expected).';
  }

  @override
  String durationMismatchMatch(String suggested) {
    return 'هذه المدة تطابق $suggested.';
  }

  @override
  String switchToEpisode(String council) {
    return 'الربط بـ$council';
  }

  @override
  String get importAnyway => 'استيراد رغم الاختلاف';

  @override
  String get ignoreFile => 'تجاهل هذا الملف';

  @override
  String get cancel => 'إلغاء';

  @override
  String get import => 'استيراد';

  @override
  String get importing => 'جارٍ استيراد الصوت...';

  @override
  String importFailed(String error) {
    return 'فشل الاستيراد: $error';
  }

  @override
  String get importNone => 'لم يتم استيراد أي ملف.';

  @override
  String importSuccess(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تم استيراد $count ملفات بنجاح.',
      one: 'تم استيراد ملف واحد بنجاح.',
    );
    return '$_temp0';
  }

  @override
  String get importWarningsTitle => 'تنبيهات الاستيراد';

  @override
  String get ok => 'حسناً';

  @override
  String noAudioTitle(String council) {
    return '$council — بلا صوت';
  }

  @override
  String get noAudioBody =>
      'لم يتم استيراد ملف صوت لهذا المجلس بعد. اختر ملفاً من جهازك ليبدأ التشغيل.';

  @override
  String get chooseFile => 'اختيار ملف';

  @override
  String get replaceAudio => 'استبدال ملف الصوت';

  @override
  String get importEpisodeAudio => 'استيراد ملف الصوت';

  @override
  String get deleteAudio => 'حذف الصوت من الجهاز';

  @override
  String get deleteAudioTitle => 'حذف ملف الصوت؟';

  @override
  String get deleteAudioBody =>
      'سيُحذف الملف من مساحة التطبيق. يمكنك استيراده مرة أخرى في أي وقت.';

  @override
  String get delete => 'حذف';

  @override
  String warningUnreadable(String name) {
    return 'تعذّر قراءة الملف: $name';
  }

  @override
  String warningNoMatch(String name) {
    return 'لم يُطابق أي مجلس: $name';
  }

  @override
  String warningDuplicate(String number, String name) {
    return 'أكثر من ملف للمجلس $number: $name';
  }

  @override
  String warningShortAudio(String number, String actual, String expected) {
    return 'صوت $number أقصر من التوقيتات ($actual مقابل $expected)';
  }

  @override
  String warningLongAudio(String number, String actual, String expected) {
    return 'صوت $number أطول من التوقيتات بكثير ($actual مقابل $expected). تأكد أنه يخص هذا المجلس.';
  }

  @override
  String warningImportFailed(String name, String error) {
    return 'فشل استيراد $name: $error';
  }

  @override
  String get followDisable => 'إيقاف متابعة الكلمة';

  @override
  String get followEnable => 'متابعة الكلمة';

  @override
  String get followPaused => 'أُوقفت متابعة الكلمة أثناء التمرير.';

  @override
  String get openFailed => 'تعذّر فتح المجلس.';

  @override
  String get back => 'رجوع';

  @override
  String get tapWordHint => 'اضغط على أي كلمة للانتقال إلى موضعها في التسجيل.';

  @override
  String get speedTooltip => 'سرعة التشغيل';

  @override
  String get rewind10 => 'تأخير 10 ثوان';

  @override
  String get play => 'تشغيل';

  @override
  String get pause => 'إيقاف مؤقت';

  @override
  String get forward10 => 'تقديم 10 ثوان';

  @override
  String get notificationsDenied =>
      'لن تظهر أزرار التشغيل في شريط الإشعارات دون إذن الإشعارات.';

  @override
  String get openSettings => 'الإعدادات';

  @override
  String get audioFolderTitle => 'مجلد التخزين';

  @override
  String get audioFolderUnset =>
      'لم يُحدّد مجلد بعد. اختر مجلد الصوتيات مرة واحدة ليقرأ التطبيق الملفات منه تلقائياً.';

  @override
  String get chooseFolder => 'اختيار مجلد';

  @override
  String get changeFolder => 'تغيير المجلد';

  @override
  String get rescanFolder => 'إعادة فحص المجلد';

  @override
  String get clearFolder => 'إلغاء ربط المجلد';

  @override
  String folderMatchedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تم ربط $count مجالس من المجلد.',
      one: 'تم ربط مجلس واحد من المجلد.',
      zero: 'لم يُعثر على ملفات مطابقة في هذا المجلد.',
    );
    return '$_temp0';
  }

  @override
  String get sourceFromFolder => 'مقروء من مجلد الصوتيات';

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String get settingsAudioSection => 'الصوتيات';

  @override
  String get settingsReaderSection => 'القراءة';

  @override
  String get settingsAboutSection => 'حول التطبيق';

  @override
  String get importAudioSubtitle => 'اختيار ملف واحد أو عدة ملفات صوتية يدوياً';

  @override
  String get clearInternalAudio => 'إزالة النسخ المستوردة داخلياً';

  @override
  String clearInternalAudioSubtitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count نسخ',
      one: 'نسخة واحدة',
    );
    return 'توجد $_temp0 داخل مساحة التطبيق';
  }

  @override
  String get clearInternalAudioConfirm =>
      'سيُحذف الصوت المنسوخ داخل التطبيق. ستبقى ملفات مجلد الصوتيات الخارجي كما هي.';

  @override
  String get clearedInternalAudio => 'تمت إزالة النسخ الداخلية.';

  @override
  String get readerFontSize => 'حجم خط النص';

  @override
  String get readerFontPreview =>
      '﴿سَبَّحَ لِلَّهِ مَا فِي السَّمَاوَاتِ وَالْأَرْضِ﴾';

  @override
  String get notesTitle => 'الفوائد والملاحظات';

  @override
  String get episodeNotesTitle => 'ملاحظات المجلس';

  @override
  String get selectSentence => 'الجملة';

  @override
  String get selectParagraph => 'الفقرة';

  @override
  String get addNote => 'ملاحظة';

  @override
  String get editNote => 'تعديل الملاحظة';

  @override
  String get noteHint => 'اكتب فائدتك أو خاطرتك هنا...';

  @override
  String get save => 'حفظ';

  @override
  String get copyText => 'نسخ';

  @override
  String get copiedText => 'تم نسخ النص.';

  @override
  String get listenHere => 'استماع';

  @override
  String get highlightSaved => 'تم حفظ التمييز.';

  @override
  String get noteSaved => 'تم حفظ الملاحظة.';

  @override
  String get noteDeleted => 'تم حذف الملاحظة.';

  @override
  String get removeHighlight => 'إزالة التمييز';

  @override
  String get noNotesYet =>
      'لا توجد تمييزات أو ملاحظات بعد.\nاضغط مطولاً على أي كلمة أثناء القراءة لتمييزها أو تدوين فائدة.';

  @override
  String get searchNotesHint => 'ابحث في الملاحظات والنصوص...';

  @override
  String get exportMarkdown => 'نسخ الكل (Markdown)';

  @override
  String get exportedNotes => 'تم نسخ جميع الفوائد إلى الحافظة.';

  @override
  String get audioMissingForNote =>
      'استورد أو اربط ملف صوت هذا المجلس أولاً لفتحه.';

  @override
  String get settingsNotesSection => 'الملاحظات والنسخ الاحتياطي';

  @override
  String get notesFolderTitle => 'مجلد الملاحظات';

  @override
  String get notesFolderUnset =>
      'لم يُحدّد مجلد للملاحظات بعد. اختر مجلداً لحفظ ملاحظاتك تلقائياً بصيغتي JSON وMarkdown واستعادتها عند التثبيت الجديد.';

  @override
  String notesFolderSynced(int count) {
    return 'تمت مزامنة الملاحظات ($count).';
  }

  @override
  String get syncNow => 'مزامنة الآن';

  @override
  String get share => 'مشاركة';

  @override
  String get lineHeightLabel => 'تباعد الأسطر';

  @override
  String get defaultSpeedLabel => 'سرعة التشغيل الافتراضية';

  @override
  String get pauseOnSelectLabel => 'إيقاف الصوت عند تحديد النص';

  @override
  String get pauseOnSelectSub =>
      'يوقف القراءة مؤقتاً أثناء تحديد كلمة أو جملة ثم يستأنفها';

  @override
  String get pauseOnNoteLabel => 'إيقاف الصوت عند كتابة ملاحظة';

  @override
  String get pauseOnNoteSub => 'يوقف القراءة تلقائياً أثناء فتح نافذة التدوين';

  @override
  String get filterAll => 'الكل';

  @override
  String get filterWithNotes => 'بملاحظات فقط';

  @override
  String get settingsStorageSection => 'التخزين والصوتيات';

  @override
  String get storageFolderUnset =>
      'اختر مجلداً على جهازك ليحفظ التطبيق فيه الملاحظات (notes) والتنزيلات (downloads) والملفات المحلية (local).';

  @override
  String get chooseSubdirTitle => 'مسار مجلد التطبيق';

  @override
  String chooseSubdirBody(String path) {
    return 'تم اختيار «$path».\nهل تريد إنشاء مجلد «هدى_للناس» بداخله أم استخدام هذا المجلد مباشرة؟';
  }

  @override
  String get createAppSubdir => 'إنشاء مجلد «هدى_للناس»';

  @override
  String get useFolderDirectly => 'استخدام المجلد مباشرة';

  @override
  String get downloadAudio => 'تحميل الصوت';

  @override
  String get downloadAll => 'تحميل الكل';

  @override
  String get downloadingStatus => 'جارٍ التحميل...';

  @override
  String downloadSuccess(String council) {
    return 'تم تحميل صوت $council.';
  }

  @override
  String downloadFailed(String error) {
    return 'تعذّر التحميل: $error';
  }

  @override
  String get updateSectionTitle => 'تحديثات التطبيق';

  @override
  String updateCurrentVersion(String version) {
    return 'الإصدار الحالي: $version';
  }

  @override
  String get updateCheck => 'التحقق من التحديثات';

  @override
  String get updateChecking => 'جارٍ التحقق من التحديثات...';

  @override
  String get updateIdleHint => 'تحقق من وجود إصدار جديد للتطبيق.';

  @override
  String get updateUpToDate => 'أنت تستخدم أحدث إصدار.';

  @override
  String get updateAvailableTitle => 'تحديث متاح';

  @override
  String updateAvailableBody(String version) {
    return 'الإصدار $version متاح الآن.';
  }

  @override
  String get updateNotes => 'ملاحظات الإصدار';

  @override
  String get updateDownload => 'تنزيل التحديث';

  @override
  String get updateDownloading => 'جارٍ تنزيل التحديث...';

  @override
  String updatePercent(int percent) {
    return 'جارٍ التنزيل... $percent%';
  }

  @override
  String get updateReady =>
      'تم تنزيل التحديث. اضغط على «تثبيت التحديث» لإكمال التثبيت.';

  @override
  String get updateInstall => 'تثبيت التحديث';

  @override
  String get updateInstallStarted =>
      'أكمل التثبيت من نافذة أندرويد. سيُغلق التطبيق بعد التثبيت؛ أعد فتحه لاستخدام الإصدار الجديد.';

  @override
  String get updateDownloadingTitle => 'جارٍ تنزيل التحديث';

  @override
  String get updateReadyTitle => 'جاهز للتثبيت';

  @override
  String get updateErrorTitle => 'تعذّر إكمال التحديث';

  @override
  String updateVersionTransition(String current, String latest) {
    return '$current → $latest';
  }

  @override
  String updateDownloadHint(String size) {
    return 'يتم تنزيل $size من GitHub، ثم يطلب منك أندرويد تثبيته.';
  }

  @override
  String updateMegabytes(String value) {
    return '$value ميجابايت';
  }

  @override
  String updateKilobytes(String value) {
    return '$value كيلوبايت';
  }

  @override
  String updateProgressBytes(String downloaded, String total) {
    return '$downloaded من $total';
  }

  @override
  String updateSpeed(String speed) {
    return '$speed في الثانية';
  }

  @override
  String get updateVerified => 'تم التحقق';

  @override
  String get updateInThisUpdate => 'في هذا التحديث';

  @override
  String get updateHideNotes => 'إخفاء ملاحظات الإصدار';

  @override
  String get updateShowNotes => 'إظهار ملاحظات الإصدار';

  @override
  String get updateCloseToInstallHint =>
      'بعد التثبيت سيُغلق أندرويد التطبيق تلقائيًا. أعد فتحه لاستخدام الإصدار الجديد.';

  @override
  String get updateHide => 'إخفاء';

  @override
  String get updatePermissionRequired =>
      'يحتاج التطبيق إلى إذن تثبيت التطبيقات من هذا المصدر. افتح الإعدادات واسمح بذلك ثم أعد المحاولة.';

  @override
  String get updatePermissionSettings => 'فتح الإعدادات';

  @override
  String get updateOpenSettingsFailed => 'تعذّر فتح إعدادات التثبيت.';

  @override
  String get updateSkip => 'تخطي هذا الإصدار';

  @override
  String get updateLater => 'لاحقاً';

  @override
  String get updateAction => 'تحديث';

  @override
  String updateBannerTitle(String version) {
    return 'تحديث متاح: $version';
  }

  @override
  String get updateBannerBody => 'اضغط لتنزيل الإصدار الجديد وتثبيته.';

  @override
  String get updateNoApkForDevice => 'لا يوجد ملف تحديث مناسب لهذا الجهاز.';

  @override
  String get updateCheckFailed =>
      'تعذّر التحقق من التحديثات. تحقق من اتصالك بالإنترنت.';

  @override
  String get updateDownloadFailed => 'تعذّر تنزيل التحديث. حاول مرة أخرى.';

  @override
  String get updateChecksumFailed => 'ملف التحديث غير مطابق. أعد المحاولة.';

  @override
  String get updateInstallFailed => 'تعذّر بدء التثبيت.';

  @override
  String get updateVersionFailed => 'تعذّر قراءة إصدار التطبيق.';

  @override
  String get telegramChannelTitle => 'القناة الرسمية على تيليجرام';

  @override
  String get telegramChannelHandle => '@huda_lennas';

  @override
  String get openLinkFailed => 'تعذّر فتح الرابط.';
}
