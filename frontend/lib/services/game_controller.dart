/// All game state in one place: game id, current question, score, streak, timer.
///
/// Screens read from here and call the methods below; no screen keeps its own
/// copy of the score or question. Uses plain [ChangeNotifier] so there is no
/// state-management dependency to learn.
library;

import 'package:flutter/foundation.dart';

import '../models/game_result.dart';
import '../models/question.dart';
import 'api_service.dart';

enum GamePhase { idle, loading, playing, answering, finished, error }

class GameController extends ChangeNotifier {
  final ApiService _api;
  GameController({ApiService? api}) : _api = api ?? ApiService();

  // --- State ---
  GamePhase phase = GamePhase.idle;
  String? gameId;
  Question? question;
  AnswerResult? lastAnswer;
  GameResult? finalResult;
  String? errorMessage;
  int score = 0;
  int streak = 0;
  int correctAnswers = 0;
  int answeredCount = 0;
  int totalQuestions = 10;
  DateTime? _questionStartedAt;

  bool _disposed = false;

  int get questionNumber => (question?.questionNumber ?? 0);
  bool get isLoading => phase == GamePhase.loading;
  bool get isPlaying => phase == GamePhase.playing;
  bool get isAnswered => phase == GamePhase.answering || phase == GamePhase.finished;

  /// True while an answer is waiting to be graded by the backend.
  bool get isGrading => phase == GamePhase.answering && lastAnswer == null;
  bool get canSubmit => phase == GamePhase.playing;
  double get progress =>
      totalQuestions == 0 ? 0 : answeredCount / totalQuestions;

  // --- Flow ---

  /// Start a new game and load the first question.
  Future<void> startGame() async {
    phase = GamePhase.loading;
    errorMessage = null;
    score = 0;
    streak = 0;
    correctAnswers = 0;
    answeredCount = 0;
    lastAnswer = null;
    finalResult = null;
    notifyListeners();

    try {
      gameId = await _api.startGame();
      await _loadNextQuestion();
    } on ApiException catch (e) {
      _fail(e.message);
    }
  }

  Future<void> _loadNextQuestion() async {
    final id = gameId;
    if (id == null) return;

    try {
      final response = await _api.getQuestion(id);

      if (!response.hasNext || response.question == null) {
        await _finishGame();
        return;
      }

      question = response.question!;
      totalQuestions = response.question!.totalQuestions;
      _questionStartedAt = DateTime.now();
      phase = GamePhase.playing;
      notifyListeners();
    } on ApiException catch (e) {
      _fail(e.message);
    }
  }

  /// Submit a title guess. Players may submit unlimited guesses in this mode.
  Future<void> submitAnswer(String? answer) async {
    if (!canSubmit || question == null) return;

    phase = GamePhase.answering;

    notifyListeners();

    try {
      final result = await _api.submitAnswer(
        gameId: gameId!,
        frameId: question!.frameId,
        answer: answer ?? '',
        responseTime: DateTime.now()
                .difference(_questionStartedAt ?? DateTime.now())
                .inMilliseconds /
            1000,
      );

      lastAnswer = result;
      score = result.score;
      streak = result.streak;
      answeredCount++;
      if (result.correct) correctAnswers++;
      notifyListeners();
    } on ApiException catch (e) {
      _fail(e.message);
    }
  }

  /// Called by the result sheet when the player taps "Next question".
  Future<void> nextQuestion() async {
    lastAnswer = null;
    phase = GamePhase.loading;
    notifyListeners();
    await _loadNextQuestion();
  }

  Future<void> _finishGame() async {
    final id = gameId;
    if (id == null) return;

    try {
      finalResult = await _api.finishGame(id);
    } on ApiException catch (e) {
      _fail(e.message);
      return;
    }
    phase = GamePhase.finished;
    notifyListeners();
  }

  void _fail(String message) {
    errorMessage = message;
    phase = GamePhase.error;
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (_disposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}