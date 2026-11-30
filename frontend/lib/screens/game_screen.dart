/// Random movie-frame game screen with a typed movie-title answer.
library;

import 'package:flutter/material.dart';

import '../models/game_result.dart';
import '../services/api_service.dart';
import '../services/game_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/game_scope.dart';
import '../widgets/question_header.dart';
import '../widgets/score_display.dart';
import 'final_result_screen.dart';
import 'result_screen.dart';

class GameScreen extends StatelessWidget {
  final GameController controller;

  const GameScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) => GameScope(
        controller: controller,
        child: const _GameView(),
      );
}

class _GameView extends StatefulWidget {
  const _GameView();

  @override
  State<_GameView> createState() => _GameViewState();
}

class _GameViewState extends State<_GameView> {
  GameController get game => GameScope.of(context);
  final answerController = TextEditingController();
  GameController? _observedGame;
  AnswerResult? _shownAnswer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => game.startGame());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final currentGame = GameScope.read(context);
    if (identical(currentGame, _observedGame)) return;

    _observedGame?.removeListener(_showAnswerResult);
    _observedGame = currentGame;
    currentGame.addListener(_showAnswerResult);
  }

  @override
  void dispose() {
    _observedGame?.removeListener(_showAnswerResult);
    answerController.dispose();
    super.dispose();
  }

  void _showAnswerResult() {
    final currentGame = _observedGame;
    final answer = currentGame?.lastAnswer;
    if (currentGame == null || answer == null || identical(answer, _shownAnswer)) {
      return;
    }

    _shownAnswer = answer;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !identical(_observedGame?.lastAnswer, answer)) return;
      openResult();
    });
  }

  Future<void> submit() async {
    FocusManager.instance.primaryFocus?.unfocus();
    await game.submitAnswer(answerController.text);
  }

  @override
  Widget build(BuildContext context) => PopScope(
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
          body: SafeArea(child: buildBody()),
        ),
      );

  Widget buildBody() {
    if (game.phase == GamePhase.error) {
      return _ErrorView(
        message: game.errorMessage ?? 'Something went wrong.',
        onRetry: game.startGame,
      );
    }
    if (game.question == null) return const _LoadingView();

    final question = game.question!;
    final answered = game.isAnswered;
    return LayoutBuilder(
      builder: (context, constraints) {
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
                          score: game.score,
                          streak: game.streak,
                          correctAnswers: game.correctAnswers,
                          totalQuestions: question.totalQuestions,
                        ),
                        SizedBox(height: compact ? 12 : 20),
                        if (question.titleHint != null) ...[
                          Text(
                            question.titleHint!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(height: compact ? 14 : 24),
                        ],
                        ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: AspectRatio(
                            aspectRatio: 16 / 9,
                            child: Image.network(
                              ApiService.assetUrl(question.imageUrl),
                              fit: BoxFit.cover,
                              loadingBuilder: (context, child, progress) {
                                if (progress == null) return child;
                                return const ColoredBox(
                                  color: AppColors.surface,
                                  child: Center(child: CircularProgressIndicator()),
                                );
                              },
                              errorBuilder: (context, error, stackTrace) => const ColoredBox(
                                color: AppColors.surface,
                                child: Center(
                                  child: Text(
                                    'Could not load this frame.',
                                    style: TextStyle(color: AppColors.textMuted),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SelectableText(
                          [
                            if (question.attribution != null) question.attribution!,
                            question.licenseName,
                            if (question.sourceUrl != null) question.sourceUrl!,
                          ].join(' · '),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted,
                          ),
                        ),
                        SizedBox(height: compact ? 16 : 24),
                        const Text(
                          'Which movie is this from?',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: answerController,
                          enabled: !answered,
                          maxLength: 255,
                          maxLines: 1,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => submit(),
                          decoration: const InputDecoration(
                            labelText: 'Movie title',
                            hintText: 'Type your answer',
                            prefixIcon: Icon(Icons.movie_creation_outlined),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            _ActionBar(
              answered: answered,
              isGrading: game.isGrading,
              onNext: openResult,
              onSubmit: submit,
            ),
          ],
        );
      },
    );
  }

  void openResult() {
    final answer = game.lastAnswer;
    if (answer == null) return;
    final isLast = game.answeredCount >= game.totalQuestions;
    showModalBottomSheet<void>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (sheetContext) => ResultSheet(
        answer: answer,
        isLastQuestion: isLast,
        onNext: () async {
          Navigator.of(sheetContext).pop();
          if (isLast) {
            await game.nextQuestion();
            goToFinalResult();
          } else {
            answerController.clear();
            await game.nextQuestion();
          }
        },
      ),
    );
  }

  void goToFinalResult() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => FinalResultScreen(controller: game)),
    );
  }
}

class _ActionBar extends StatelessWidget {
  final bool answered;
  final bool isGrading;
  final VoidCallback onNext;
  final VoidCallback onSubmit;

  const _ActionBar({
    required this.answered,
    required this.isGrading,
    required this.onNext,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.divider)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: SizedBox(
          width: double.infinity,
          child: answered
              ? FilledButton(
                  onPressed: isGrading ? null : onNext,
                  child: isGrading
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                        : const Text('View Answer'),
                )
              : FilledButton(
                  onPressed: isGrading ? null : onSubmit,
                  child: const Text('Submit guess'),
                ),
        ),
      );
}

class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) => const Center(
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

class _ErrorView extends StatelessWidget {
  final String message;
  final Future<void> Function() onRetry;

  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('⚠️', style: TextStyle(fontSize: 44)),
              const SizedBox(height: 16),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 24),
              FilledButton(onPressed: onRetry, child: const Text('Try again')),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Back to home'),
              ),
            ],
          ),
        ),
      );
}
