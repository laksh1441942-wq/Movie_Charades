/// "Question 3 / 10" plus the progress bar.
library;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class QuestionHeader extends StatelessWidget {
  final int questionNumber;
  final int totalQuestions;
  final String? difficulty;

  const QuestionHeader({
    super.key,
    required this.questionNumber,
    required this.totalQuestions,
    this.difficulty,
  });

  @override
  Widget build(BuildContext context) {
    final fraction = totalQuestions == 0 ? 0.0 : questionNumber / totalQuestions;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Question $questionNumber / $totalQuestions',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            if (difficulty != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  difficulty!.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 5,
            backgroundColor: AppColors.surfaceHigh,
            valueColor: const AlwaysStoppedAnimation(AppColors.primary),
          ),
        ),
      ],
    );
  }
}