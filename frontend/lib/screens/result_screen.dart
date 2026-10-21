/// Answer result sheet: correct or wrong, points earned, and Next Question.
///
/// Shown as a bottom sheet over the game screen right after an answer.
library;

import 'package:flutter/material.dart';

import '../models/game_result.dart';
import '../theme/app_theme.dart';

class ResultSheet extends StatelessWidget {
  final AnswerResult answer;
  final VoidCallback onNext;
  final bool isLastQuestion;

  const ResultSheet({
    super.key,
    required this.answer,
    required this.onNext,
    this.isLastQuestion = false,
  });

  @override
  Widget build(BuildContext context) {
    final correct = answer.correct;
    final color = correct ? AppColors.correct : AppColors.wrong;

    return SafeArea(
      child: ConstrainedBox(
        // Keep the sheet a full-width card without outgrowing short screens.
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Everything above the action scrolls if the screen is short.
              Flexible(
                child: SingleChildScrollView(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 8),
                          // Emoji scales in for a bit of reward.
                          TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0.6, end: 1),
                            duration: const Duration(milliseconds: 260),
                            curve: Curves.easeOutBack,
                            builder: (context, value, child) =>
                                Transform.scale(scale: value, child: child),
                            child: Text(
                              correct ? '✅' : '❌',
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 46),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            correct ? 'Correct!' : 'Wrong!',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                              color: color,
                            ),
                          ),
                          if (correct && answer.points > 0) ...[
                            const SizedBox(height: 8),
                            Text(
                              '+${answer.points} points',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(18),
                            decoration: AppTheme.panelDecoration,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  correct ? 'That was it:' : 'Correct answer:',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.8,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  answer.correctText,
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (answer.explanation != null) ...[
                                  const SizedBox(height: 10),
                                  Text(
                                    '“${answer.explanation}”',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontStyle: FontStyle.italic,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              _MiniStat(label: 'Score', value: '${answer.score}'),
                              _MiniStat(
                                label: 'Streak',
                                value: '${answer.streak}',
                                accent: answer.streak >= 3
                                    ? AppColors.secondary
                                    : null,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: onNext,
                  child: Text(isLastQuestion ? 'See Results' : 'Next Question'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final Color? accent;

  const _MiniStat({required this.label, required this.value, this.accent});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: accent ?? AppColors.textPrimary,
          ),
        ),
        Text(label, style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
      ],
    );
  }
}