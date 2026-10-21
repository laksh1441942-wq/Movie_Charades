/// Countdown bar for the current question. Turns red under 3 seconds.
library;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class TimerDisplay extends StatelessWidget {
  final double remainingSeconds;
  final double timeLimit;
  final bool running;

  const TimerDisplay({
    super.key,
    required this.remainingSeconds,
    required this.timeLimit,
    this.running = true,
  });

  bool get _isLow => remainingSeconds <= 3;

  @override
  Widget build(BuildContext context) {
    final fraction = timeLimit <= 0 ? 0.0 : (remainingSeconds / timeLimit).clamp(0.0, 1.0);
    final color = _isLow ? AppColors.wrong : AppColors.secondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'TIME LEFT',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: AppColors.textMuted,
              ),
            ),
            Text(
              '${remainingSeconds.ceil()}s',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 6,
            backgroundColor: AppColors.surfaceHigh,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
    );
  }
}