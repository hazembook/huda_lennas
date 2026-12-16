import 'package:flutter/material.dart';

import '../../core/palette.dart';
import '../../l10n/app_localizations.dart';
import '../../services/update_service.dart';
import '../../state/update_controller.dart';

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
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(l10n.updateInstall),
            content: Text(l10n.updatePermissionRequired),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                onPressed: () async {
                  Navigator.of(dialogContext).pop();
                  await updates.openInstallPermissionSettings();
                },
                child: Text(l10n.updatePermissionSettings),
              ),
            ],
          ),
        );
      case InstallOutcome.failed:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.updateFailed(updates.error ?? ''))),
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
                if (phase == UpdatePhase.error && updates.error != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    l10n.updateFailed(updates.error!),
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
                        if (updates.downloadedPath == null) {
                          updates.download();
                        } else {
                          _install(context, l10n);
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
