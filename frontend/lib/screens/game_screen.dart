/// Game screen: audio clue, timer, score and the four answer options.
///
/// All state lives in [GameController]; this screen only renders it and
/// forwards taps.
library;

import 'package:flutter/material.dart';

import '../services/game_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/answer_button.dart';
import '../widgets/audio_player.dart';
import '../widgets/game_scope.dart';
import '../widgets/question_header.dart';
import '../widgets/score_display.dart';
import '../widgets/timer_display.dart';
import 'final_result_screen.dart';
import 'result_screen.dart';

class GameScreen extends StatelessWidget {
  final GameController controller;

  const GameScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return GameScope(
      controller: controller,
      child: const _GameView(),
    );
  }
}

class _GameView extends StatefulWidget {
  const _GameView();

  @override
  State<_GameView> createState() => _GameViewState();
}

class _GameViewState extends State<_GameView> {
  GameController get _game => GameScope.of(context);

  /// Selection is tied to a question id so it resets automatically when the
  /// next question loads.
  int? _selectedForQuestion;
  int? _selectedOption;

  @override
  void initState() {
    super.initState();
    // Start the game the first time this screen appears.
    WidgetsBinding.instance.addPostFrameCallback((_) => _game.startGame());
  }

  int? get _selectedHere {
    final questionId = _game.question?.questionId;
    return _selectedForQuestion == questionId ? _selectedOption : null;
  }

  AnswerState _stateFor(int index) {
    final answer = _game.lastAnswer;
    final selected = _selectedHere;

    // Before answering: only show what the player tapped.
    if (answer == null) {
      return selected == index ? AnswerState.selected : AnswerState.idle;
    }

    // After answering: reveal the right one and mark the wrong one.
    if (index == answer.correctOption) return AnswerState.correct;
    if (index == selected) return AnswerState.wrong;
    return AnswerState.dimmed;
  }

  Future<void> _select(int index) async {
    setState(() {
      _selectedForQuestion = _game.question?.questionId;
      _selectedOption = index;
    });
    await _game.submitAnswer(index);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: const Text('MovieGuess'),
        ),
        body: SafeArea(child: _buildBody()),
      ),
    );
  }

  Widget _buildBody() {
    if (_game.phase == GamePhase.error) {
      return _ErrorView(
        message: _game.errorMessage ?? 'Something went wrong.',
        onRetry: _game.startGame,
      );
    }

    // No question loaded yet: show the spinner.
    if (_game.question == null) return const _LoadingView();

    return _playView();
  }

  Widget _playView() {
    final question = _game.question!;
    final answered = _game.isAnswered;

    return LayoutBuilder(
      builder: (context, constraints) {
        // On short screens tighten the vertical rhythm.
        final compact = constraints.maxHeight < 700;

        return Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        QuestionHeader(
                          questionNumber: question.questionNumber,
                          totalQuestions: question.totalQuestions,
                          difficulty: question.difficulty,
                        ),
                        SizedBox(height: compact ? 12 : 20),
                        ScoreDisplay(
                          score: _game.score,
                          streak: _game.streak,
                          correctAnswers: _game.correctAnswers,
                          totalQuestions: question.totalQuestions,
                        ),
                        SizedBox(height: compact ? 12 : 20),
                        TimerDisplay(
                          remainingSeconds: _game.remainingSeconds,
                          timeLimit: question.timeLimit.toDouble(),
                          running: !answered,
                        ),
                        SizedBox(height: compact ? 14 : 24),
                        AudioPlayerWidget(
                          audio: _game.audio,
                          enabled: !answered,
                          onPlay: _game.audio.hasFinished
                              ? _game.audio.replay
                              : _game.audio.play,
                          onReplay: _game.audio.replay,
                        ),
                        SizedBox(height: compact ? 16 : 24),
                        Text(
                          'Which movie is this from?',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 12),
                        for (var i = 0; i < question.options.length; i++) ...[
                          AnswerButton(
                            label: question.options[i],
                            index: i + 1,
                            state: _stateFor(i + 1),
                            onTap: answered ? null : () => _select(i + 1),
                          ),
                          if (i != question.options.length - 1)
                            const SizedBox(height: 10),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // Pinned so the primary action is reachable without scrolling.
            _ActionBar(
              answered: answered,
              isGrading: _game.isGrading,
              isLastQuestion: _game.answeredCount >= _game.totalQuestions,
              onNext: _openResult,
              onSkip: () => _game.submitAnswer(null),
            ),
          ],
        );
      },
    );
  }

  void _openResult() {
    final answer = _game.lastAnswer;
    if (answer == null) return;

    // The last question goes straight to the summary instead of another round.
    final isLast = _game.answeredCount >= _game.totalQuestions;

    showModalBottomSheet<void>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      // Without this the sheet is capped at 9/16 of the screen and overflows.
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (sheetContext) => ResultSheet(
        answer: answer,
        isLastQuestion: isLast,
        onNext: () async {
          Navigator.of(sheetContext).pop();
          if (isLast) {
            await _game.nextQuestion(); // backend returns "no more questions"
            _goToFinalResult();
          } else {
            await _game.nextQuestion();
          }
        },
      ),
    );
  }

  /// Swap this screen for the summary once the game is over.
  void _goToFinalResult() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => FinalResultScreen(controller: _game)),
    );
  }
}

/// Pinned bottom bar: shows the primary action once answered, Skip before that.
class _ActionBar extends StatelessWidget {
  final bool answered;
  final bool isGrading;
  final bool isLastQuestion;
  final VoidCallback onNext;
  final VoidCallback onSkip;

  const _ActionBar({
    required this.answered,
    required this.isGrading,
    required this.isLastQuestion,
    required this.onNext,
    required this.onSkip,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: answered
              ? FilledButton(
                  // Nothing to show until the backend has graded the answer.
                  onPressed: isGrading ? null : onNext,
                  child: isGrading
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(isLastQuestion ? 'See Results' : 'See Result'),
                )
              : TextButton(
                  onPressed: onSkip,
                  child: const Text('Skip question'),
                ),
        ),
      ),
    );
  }
}

class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: AppColors.primary),
          SizedBox(height: 20),
          Text('Loading question…', style: TextStyle(color: AppColors.textMuted)),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final Future<void> Function() onRetry;

  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('⚠️', style: TextStyle(fontSize: 44)),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, color: AppColors.textMuted),
            ),
            const SizedBox(height: 24),
            FilledButton(onPressed: onRetry, child: const Text('Try again')),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Back to home'),
            ),
          ],
        ),
      ),
    );
  }
}