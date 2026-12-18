import 'package:flutter/material.dart';

import '../../core/palette.dart';
import '../../l10n/app_localizations.dart';
import '../../services/update_service.dart';
import '../../state/update_controller.dart';
import 'update_error_text.dart';

Future<void> showUpdateDialog(BuildContext context, UpdateController updates) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _UpdateSheet(updates: updates),
  );
}

class _UpdateSheet extends StatefulWidget {
  const _UpdateSheet({required this.updates});

  final UpdateController updates;

  @override
  State<_UpdateSheet> createState() => _UpdateSheetState();
}

class _UpdateSheetState extends State<_UpdateSheet> {
  bool _showNotes = true;

  Future<void> _install(BuildContext context, AppLocalizations l10n) async {
    final outcome = await widget.updates.install();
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
            await widget.updates.openInstallPermissionSettings();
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
          SnackBar(
            content: Text(updateErrorText(l10n, widget.updates.errorKind)),
          ),
        );
    }
  }

  void _retry(UpdateController updates, AppLocalizations l10n) {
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
  }

  String _formatSize(AppLocalizations l10n, int bytes) {
    if (bytes >= 1024 * 1024) {
      final mb = bytes / (1024 * 1024);
      final value = mb >= 10 ? mb.toStringAsFixed(0) : mb.toStringAsFixed(1);
      return l10n.updateMegabytes(value);
    }
    final kb = (bytes / 1024).ceil();
    return l10n.updateKilobytes('$kb');
  }

  Widget _statusIcon(UpdatePhase phase) {
    final (icon, color) = switch (phase) {
      UpdatePhase.ready => (Icons.check_rounded, const Color(0xFF2E7D32)),
      UpdatePhase.error => (Icons.error_outline, const Color(0xFFB3261E)),
      UpdatePhase.downloading => (Icons.downloading_rounded, accent),
      _ => (Icons.system_update_alt_rounded, accent),
    };
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: color, size: 26),
    );
  }

  String _title(AppLocalizations l10n, UpdatePhase phase) {
    return switch (phase) {
      UpdatePhase.downloading => l10n.updateDownloadingTitle,
      UpdatePhase.ready => l10n.updateReadyTitle,
      UpdatePhase.error => l10n.updateErrorTitle,
      _ => l10n.updateAvailableTitle,
    };
  }

  Widget _downloadingBody(
    AppLocalizations l10n,
    UpdateController updates,
    int size,
  ) {
    final progress = updates.progress;
    final percent = progress == null ? null : (progress * 100).round();
    final speed = updates.bytesPerSecond;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 22),
        Center(
          child: SizedBox(
            width: 140,
            height: 140,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 8,
                    backgroundColor: line,
                    color: accent,
                  ),
                ),
                Text(
                  percent == null ? '…' : '$percent%',
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Center(
          child: Text(
            size > 0
                ? l10n.updateProgressBytes(
                    _formatSize(l10n, updates.downloadedBytes),
                    _formatSize(l10n, size),
                  )
                : l10n.updateDownloading,
            style: const TextStyle(fontSize: 13, color: muted),
          ),
        ),
        if (speed != null && speed > 0) ...[
          const SizedBox(height: 4),
          Center(
            child: Text(
              l10n.updateSpeed(_formatSize(l10n, speed.round())),
              style: const TextStyle(fontSize: 12, color: muted),
            ),
          ),
        ],
      ],
    );
  }

  Widget _readyBody(AppLocalizations l10n, int size) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 18),
        Center(
          child: Container(
            width: 140,
            height: 140,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check_rounded, size: 78, color: accent),
          ),
        ),
        const SizedBox(height: 14),
        Center(
          child: Text(
            size > 0
                ? '${_formatSize(l10n, size)} · ${l10n.updateVerified}'
                : l10n.updateVerified,
            style: const TextStyle(fontSize: 13, color: muted),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          l10n.updateCloseToInstallHint,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, height: 1.7),
        ),
      ],
    );
  }

  List<Widget> _actions(
    BuildContext context,
    AppLocalizations l10n,
    UpdateController updates,
    UpdatePhase phase,
    bool busy,
  ) {
    final laterButton = OutlinedButton(
      onPressed: () => Navigator.of(context).pop(),
      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      child: Text(l10n.updateLater),
    );
    return switch (phase) {
      UpdatePhase.available => [
        FilledButton.icon(
          onPressed: () => updates.download(),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          icon: const Icon(Icons.download_rounded),
          label: Text(l10n.updateDownload),
        ),
        const SizedBox(height: 10),
        laterButton,
        const SizedBox(height: 2),
        TextButton(
          onPressed: () async {
            await updates.skip();
            if (context.mounted) Navigator.of(context).pop();
          },
          child: Text(l10n.updateSkip),
        ),
      ],
      UpdatePhase.downloading => [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
          ),
          child: Text(l10n.updateHide),
        ),
      ],
      UpdatePhase.ready => [
        FilledButton.icon(
          onPressed: () => _install(context, l10n),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          icon: const Icon(Icons.install_mobile_rounded),
          label: Text(l10n.updateInstall),
        ),
        const SizedBox(height: 10),
        laterButton,
      ],
      UpdatePhase.error => [
        FilledButton(
          onPressed: () => _retry(updates, l10n),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          child: Text(l10n.retry),
        ),
        const SizedBox(height: 10),
        laterButton,
      ],
      _ => [
        OutlinedButton(
          onPressed: busy ? null : () => Navigator.of(context).pop(),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
          ),
          child: Text(l10n.updateLater),
        ),
      ],
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: widget.updates,
      builder: (context, _) {
        final updates = widget.updates;
        final manifest = updates.manifest;
        final phase = updates.phase;
        final busy =
            phase == UpdatePhase.downloading || phase == UpdatePhase.checking;
        final size = updates.deviceApk?.size ?? 0;
        final current = updates.currentVersion;
        final latest = manifest?.versionName ?? '';
        final notes = manifest?.notes.trim() ?? '';

        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.9,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      _statusIcon(phase),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _title(l10n, phase),
                              style: const TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w700,
                                height: 1.2,
                              ),
                            ),
                            if (current.isNotEmpty && latest.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Directionality(
                                textDirection: TextDirection.ltr,
                                child: Text(
                                  l10n.updateVersionTransition(current, latest),
                                  textAlign: TextAlign.start,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: muted,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (phase == UpdatePhase.available) ...[
                    const SizedBox(height: 16),
                    if (size > 0)
                      Text(
                        l10n.updateDownloadHint(_formatSize(l10n, size)),
                        style: const TextStyle(fontSize: 14, height: 1.7),
                      ),
                    if (notes.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.updateInThisUpdate,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: accentDark,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () =>
                                setState(() => _showNotes = !_showNotes),
                            child: Text(
                              _showNotes
                                  ? l10n.updateHideNotes
                                  : l10n.updateShowNotes,
                            ),
                          ),
                        ],
                      ),
                      if (_showNotes) ...[
                        const SizedBox(height: 2),
                        Text(
                          notes,
                          style: const TextStyle(fontSize: 14, height: 1.8),
                        ),
                      ],
                    ],
                  ],
                  if (phase == UpdatePhase.downloading)
                    _downloadingBody(l10n, updates, size),
                  if (phase == UpdatePhase.ready) _readyBody(l10n, size),
                  if (phase == UpdatePhase.error) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFB3261E).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        updateErrorText(l10n, updates.errorKind),
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.6,
                          color: Color(0xFFB3261E),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  ..._actions(context, l10n, updates, phase, busy),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
