/// Score, streak and correct-count chips shown above the question.
library;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class ScoreDisplay extends StatelessWidget {
  final int score;
  final int streak;
  final int correctAnswers;
  final int totalQuestions;

  const ScoreDisplay({
    super.key,
    required this.score,
    required this.streak,
    this.correctAnswers = 0,
    this.totalQuestions = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: _Chip(icon: Icons.star_rounded, label: '$score', color: AppColors.primary)),
        const SizedBox(width: 10),
        Expanded(
          child: _Chip(
            icon: Icons.local_fire_department_rounded,
            label: '$streak',
            color: streak >= 3 ? AppColors.secondary : AppColors.textMuted,
          ),
        ),
        if (totalQuestions > 0) ...[
          const SizedBox(width: 10),
          Expanded(
            child: _Chip(
              icon: Icons.check_circle_rounded,
              label: '$correctAnswers/$totalQuestions',
              color: AppColors.correct,
            ),
          ),
        ],
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _Chip({required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}