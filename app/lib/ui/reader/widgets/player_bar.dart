import 'package:flutter/material.dart';

import '../../../core/palette.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/catalog.dart';

class PlayerBar extends StatelessWidget {
  const PlayerBar({
    super.key,
    required this.position,
    required this.duration,
    required this.playing,
    required this.speed,
    required this.follow,
    required this.onTogglePlay,
    required this.onToggleFollow,
    required this.onSeekRelative,
    required this.onSpeedChanged,
    required this.onSeekStart,
    required this.onSeekEnd,
    required this.onScrub,
  });

  final ValueNotifier<Duration> position;
  final Duration duration;
  final bool playing;
  final double speed;
  final bool follow;
  final VoidCallback onTogglePlay;
  final VoidCallback onToggleFollow;
  final ValueChanged<int> onSeekRelative;
  final ValueChanged<double> onSpeedChanged;
  final VoidCallback onSeekStart;
  final ValueChanged<double> onSeekEnd;
  final ValueChanged<double> onScrub;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final maxSeconds = duration.inMilliseconds / 1000.0;

    return Container(
      decoration: const BoxDecoration(
        color: paperSoft,
        border: Border(top: BorderSide(color: line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ValueListenableBuilder<Duration>(
                valueListenable: position,
                builder: (context, value, _) {
                  final seconds = value.inMilliseconds / 1000.0;
                  final clamped = seconds.clamp(0.0, maxSeconds);
                  return Column(
                    children: [
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 3,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 6,
                          ),
                          overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: 14,
                          ),
                        ),
                        child: Slider(
                          value: clamped,
                          max: maxSeconds <= 0 ? 1 : maxSeconds,
                          onChangeStart: (_) => onSeekStart(),
                          onChanged: onScrub,
                          onChangeEnd: onSeekEnd,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              formatDuration(clamped),
                              textDirection: TextDirection.ltr,
                              style: const TextStyle(
                                fontSize: 12,
                                color: muted,
                              ),
                            ),
                            Text(
                              formatDuration(maxSeconds),
                              textDirection: TextDirection.ltr,
                              style: const TextStyle(
                                fontSize: 12,
                                color: muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton(
                    tooltip: follow ? l10n.followDisable : l10n.followEnable,
                    onPressed: onToggleFollow,
                    icon: Icon(
                      follow
                          ? Icons.my_location
                          : Icons.location_disabled_outlined,
                      color: follow ? accent : muted,
                    ),
                  ),
                  _StepSeekButton(
                    tooltip: l10n.rewind10,
                    icon: Icons.rotate_right,
                    badge: '-10',
                    onPressed: () => onSeekRelative(-10),
                  ),
                  IconButton.filled(
                    iconSize: 32,
                    tooltip: playing ? l10n.pause : l10n.play,
                    onPressed: onTogglePlay,
                    icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                  ),
                  _StepSeekButton(
                    tooltip: l10n.forward10,
                    icon: Icons.rotate_left,
                    badge: '+10',
                    onPressed: () => onSeekRelative(10),
                  ),
                  PopupMenuButton<double>(
                    tooltip: l10n.speedTooltip,
                    initialValue: speed,
                    onSelected: onSpeedChanged,
                    itemBuilder: (context) => [
                      for (final value in [0.75, 1.0, 1.25, 1.5, 1.75, 2.0])
                        PopupMenuItem(
                          value: value,
                          child: Text(
                            '${value.toStringAsFixed(2)}×',
                            textDirection: TextDirection.ltr,
                          ),
                        ),
                    ],
                    child: SizedBox(
                      width: 52,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          '${speed.toStringAsFixed(2)}×',
                          textDirection: TextDirection.ltr,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13,
                            color: accentDark,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepSeekButton extends StatelessWidget {
  const _StepSeekButton({
    required this.tooltip,
    required this.icon,
    required this.badge,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final String badge;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 22),
          Text(
            badge,
            textDirection: TextDirection.ltr,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              height: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}
