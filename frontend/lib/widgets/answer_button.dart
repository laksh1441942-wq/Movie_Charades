/// One tappable answer option.
///
/// Shows its own state: idle, selected, correct or wrong. Disabled once the
/// question is answered.
library;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum AnswerState { idle, selected, correct, wrong, dimmed }

class AnswerButton extends StatelessWidget {
  final String label;
  final int index; // 1-4, matches the option numbering the player sees
  final AnswerState state;
  final VoidCallback? onTap;

  const AnswerButton({
    super.key,
    required this.label,
    required this.index,
    this.state = AnswerState.idle,
    this.onTap,
  });

  bool get _isEnabled => state == AnswerState.idle && onTap != null;

  Color get _borderColor => switch (state) {
        AnswerState.correct => AppColors.correct,
        AnswerState.wrong => AppColors.wrong,
        AnswerState.selected => AppColors.primary,
        _ => AppColors.divider,
      };

  Color get _fillColor => switch (state) {
        AnswerState.correct => AppColors.correct.withValues(alpha: 0.14),
        AnswerState.wrong => AppColors.wrong.withValues(alpha: 0.14),
        AnswerState.selected => AppColors.primary.withValues(alpha: 0.10),
        _ => AppColors.surface,
      };

  Color get _textColor => switch (state) {
        AnswerState.dimmed => AppColors.textMuted.withValues(alpha: 0.6),
        _ => AppColors.textPrimary,
      };

  String? get _badge => switch (state) {
        AnswerState.correct => '✓',
        AnswerState.wrong => '✕',
        AnswerState.selected => '•',
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: _fillColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _borderColor, width: state == AnswerState.idle ? 1 : 2),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _isEnabled ? onTap : null,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Row(
              children: [
                _OptionLetter(index: index, isCorrect: state == AnswerState.correct),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: _textColor,
                    ),
                  ),
                ),
                if (_badge != null) ...[
                  const SizedBox(width: 10),
                  Text(
                    _badge!,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: _borderColor,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OptionLetter extends StatelessWidget {
  final int index;
  final bool isCorrect;

  const _OptionLetter({required this.index, required this.isCorrect});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isCorrect ? AppColors.correct : AppColors.surfaceHigh,
        shape: BoxShape.circle,
      ),
      child: Text(
        String.fromCharCode(64 + index), // 1 -> A, 2 -> B ...
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: isCorrect ? AppColors.background : AppColors.textMuted,
        ),
      ),
    );
  }
}