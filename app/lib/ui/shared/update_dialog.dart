import 'package:flutter/material.dart';

import '../../core/palette.dart';
import '../../l10n/app_localizations.dart';
import '../../services/update_service.dart';
import '../../state/update_controller.dart';
import 'update_error_text.dart';

Future<void> showUpdateDialog(BuildContext context, UpdateController updates) {
  return showDialog<void>(
    context: context,
    builder: (_) => _UpdateDialog(updates: updates),
  );
}

class _UpdateDialog extends StatelessWidget {
  const _UpdateDialog({required this.updates});

  final UpdateController updates;

  Future<void> _install(BuildContext context, AppLocalizations l10n) async {
    final outcome = await updates.install();
    if (!context.mounted) return;
    switch (outcome) {
      case InstallOutcome.started:
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.updateInstallStarted)),
        );
      case InstallOutcome.permissionRequired:
        final openSettings = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(l10n.updateInstall),
            content: Text(l10n.updatePermissionRequired),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(l10n.updatePermissionSettings),
              ),
            ],
          ),
        );
        if (openSettings == true) {
          try {
            await updates.openInstallPermissionSettings();
          } catch (_) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(l10n.updateOpenSettingsFailed)),
              );
            }
          }
        }
      case InstallOutcome.failed:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(updateErrorText(l10n, updates.errorKind))),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: updates,
      builder: (context, _) {
        final manifest = updates.manifest;
        final phase = updates.phase;
        final busy =
            phase == UpdatePhase.downloading || phase == UpdatePhase.checking;

        return AlertDialog(
          title: Text(l10n.updateAvailableTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (manifest != null) ...[
                  Text(
                    l10n.updateAvailableBody(manifest.versionName),
                    style: const TextStyle(fontSize: 15, height: 1.6),
                  ),
                  if (manifest.notes.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      l10n.updateNotes,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: accentDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      manifest.notes,
                      style: const TextStyle(fontSize: 14, height: 1.7),
                    ),
                  ],
                ],
                if (phase == UpdatePhase.downloading) ...[
                  const SizedBox(height: 16),
                  LinearProgressIndicator(value: updates.progress),
                  const SizedBox(height: 8),
                  Text(
                    updates.progress == null
                        ? l10n.updateDownloading
                        : l10n.updatePercent((updates.progress! * 100).round()),
                    style: const TextStyle(fontSize: 13, color: muted),
                  ),
                ],
                if (phase == UpdatePhase.ready) ...[
                  const SizedBox(height: 14),
                  Text(
                    l10n.updateReady,
                    style: const TextStyle(fontSize: 14, color: accentDark),
                  ),
                ],
                if (phase == UpdatePhase.error) ...[
                  const SizedBox(height: 14),
                  Text(
                    updateErrorText(l10n, updates.errorKind),
                    style: const TextStyle(fontSize: 13, color: Colors.red),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            if (phase == UpdatePhase.available) ...[
              TextButton(
                onPressed: () async {
                  await updates.skip();
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: Text(l10n.updateSkip),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.updateLater),
              ),
              FilledButton(
                onPressed: () => updates.download(),
                child: Text(l10n.updateDownload),
              ),
            ] else if (phase == UpdatePhase.ready) ...[
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.updateLater),
              ),
              FilledButton(
                onPressed: () => _install(context, l10n),
                child: Text(l10n.updateInstall),
              ),
            ] else if (phase == UpdatePhase.error) ...[
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.updateLater),
              ),
              FilledButton(
                onPressed: busy
                    ? null
                    : () {
                        switch (updates.errorKind) {
                          case UpdateError.checkFailed:
                          case UpdateError.noApkForDevice:
                          case UpdateError.versionInfoFailed:
                            updates.check();
                          case UpdateError.downloadFailed:
                          case UpdateError.checksumMismatch:
                            updates.download();
                          case UpdateError.installFailed:
                            if (updates.downloadedPath == null) {
                              updates.check();
                            } else {
                              _install(context, l10n);
                            }
                          case UpdateError.none:
                            if (updates.downloadedPath == null) {
                              updates.download();
                            } else {
                              _install(context, l10n);
                            }
                        }
                      },
                child: Text(l10n.retry),
              ),
            ] else ...[
              TextButton(
                onPressed: busy ? null : () => Navigator.of(context).pop(),
                child: Text(l10n.updateLater),
              ),
            ],
          ],
        );
      },
    );
  }
}
