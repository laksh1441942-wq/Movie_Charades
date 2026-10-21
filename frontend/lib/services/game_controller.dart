/// All game state in one place: game id, current question, score, streak, timer.
///
/// Screens read from here and call the methods below; no screen keeps its own
/// copy of the score or question. Uses plain [ChangeNotifier] so there is no
/// state-management dependency to learn.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/game_result.dart';
import '../models/question.dart';
import 'api_service.dart';
import 'audio_service.dart';

enum GamePhase { idle, loading, playing, answering, finished, error }

class GameController extends ChangeNotifier {
  final ApiService _api;
  final AudioService audio;

  GameController({ApiService? api, AudioService? audio})
      : _api = api ?? ApiService(),
        audio = audio ?? AudioService();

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
  double remainingSeconds = 0;
  int totalQuestions = 10;

  Timer? _timer;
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
      remainingSeconds = response.question!.timeLimit.toDouble();
      phase = GamePhase.playing;
      _questionStartedAt = DateTime.now();
      notifyListeners();

      // Load the clip, then let the player start it. Autoplay would be
      // blocked on mobile until the first tap anyway.
      await audio.load(question!.audioUrl);
      await audio.play();

      _startTimer();
    } on ApiException catch (e) {
      _fail(e.message);
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      // A tick can already be in flight when the app is torn down.
      if (_disposed) return;

      if (remainingSeconds <= 0) {
        // Time is up: submit with no selection, which grades as a miss.
        submitAnswer(null);
        return;
      }
      remainingSeconds = (remainingSeconds - 0.1).clamp(0.0, remainingSeconds);
      notifyListeners();
    });
  }

  /// Submit an answer. [option] is 1-4, or null when the timer ran out.
  Future<void> submitAnswer(int? option) async {
    if (!canSubmit || question == null) return;

    _timer?.cancel();
    phase = GamePhase.answering;

    final elapsed = _questionStartedAt == null
        ? question!.timeLimit.toDouble()
        : DateTime.now().difference(_questionStartedAt!).inMilliseconds / 1000.0;

    notifyListeners();

    try {
      final result = await _api.submitAnswer(
        gameId: gameId!,
        questionId: question!.questionId,
        // 0 tells the backend the timer ran out, which always grades wrong.
        selectedOption: option ?? 0,
        responseTime: elapsed.clamp(0, question!.timeLimit.toDouble()),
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
    _timer?.cancel();
    final id = gameId;
    if (id == null) return;

    try {
      finalResult = await _api.finishGame(id);
    } on ApiException catch (e) {
      _fail(e.message);
      return;
    }
    phase = GamePhase.finished;
    await audio.replay().catchError((_) {});
    notifyListeners();
  }

  void _fail(String message) {
    _timer?.cancel();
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
    _timer?.cancel();
    audio.dispose();
    super.dispose();
  }
}