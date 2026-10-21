/// Large circular play button plus the elapsed clip time.
///
/// Takes the [AudioService] so it can subscribe to playback ticks itself; the
/// screen does not have to forward audio events.
library;

import 'package:flutter/material.dart';

import '../services/audio_service.dart';
import '../theme/app_theme.dart';

class AudioPlayerWidget extends StatefulWidget {
  final AudioService audio;
  final VoidCallback? onPlay;
  final VoidCallback? onReplay;
  final bool enabled;

  const AudioPlayerWidget({
    super.key,
    required this.audio,
    this.onPlay,
    this.onReplay,
    this.enabled = true,
  });

  @override
  State<AudioPlayerWidget> createState() => _AudioPlayerWidgetState();
}

class _AudioPlayerWidgetState extends State<AudioPlayerWidget> {
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  static String _format(Duration d) {
    final minutes = d.inMinutes.toString().padLeft(2, '0');
    final seconds = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  void initState() {
    super.initState();
    widget.audio.onTick = _handleTick;
  }

  @override
  void didUpdateWidget(covariant AudioPlayerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.audio != widget.audio) {
      oldWidget.audio.onTick = null;
      widget.audio.onTick = _handleTick;
    }
  }

  void _handleTick(Duration position, Duration duration) {
    if (!mounted) return;
    setState(() {
      _position = position;
      _duration = duration;
    });
  }

  @override
  void dispose() {
    widget.audio.onTick = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasDuration = _duration.inMilliseconds > 0;
    final active = widget.enabled;

    return Column(
      children: [
        Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: active ? widget.onPlay : null,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 132,
              height: 132,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: active ? AppColors.primary : AppColors.surfaceHigh,
                border: Border.all(
                  color: active ? AppColors.primary : AppColors.divider,
                  width: 2,
                ),
              ),
              child: Icon(
                Icons.play_arrow_rounded,
                size: 62,
                color: active ? AppColors.background : AppColors.textMuted,
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          hasDuration ? _format(_position) : '--:--',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: AppColors.textMuted,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 10),
        TextButton.icon(
          onPressed: active ? widget.onReplay : null,
          icon: const Icon(Icons.replay_rounded, size: 18),
          label: const Text('Replay'),
          style: TextButton.styleFrom(foregroundColor: AppColors.secondary),
        ),
      ],
    );
  }
}