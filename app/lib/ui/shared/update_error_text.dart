import '../../l10n/app_localizations.dart';
import '../../services/update_service.dart';

String updateErrorText(AppLocalizations l10n, UpdateError errorKind) {
  switch (errorKind) {
    case UpdateError.versionInfoFailed:
      return l10n.updateVersionFailed;
    case UpdateError.checkFailed:
      return l10n.updateCheckFailed;
    case UpdateError.noApkForDevice:
      return l10n.updateNoApkForDevice;
    case UpdateError.downloadFailed:
      return l10n.updateDownloadFailed;
    case UpdateError.checksumMismatch:
      return l10n.updateChecksumFailed;
    case UpdateError.installFailed:
      return l10n.updateInstallFailed;
    case UpdateError.none:
      return l10n.updateCheckFailed;
  }
}
