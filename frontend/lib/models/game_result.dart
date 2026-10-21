/// Result models: one answer outcome and the end-of-game summary.
library;

/// Result of POST /api/game/answer.
class AnswerResult {
  final bool correct;
  final int correctOption;
  final String correctText;
  final int points;
  final int score;
  final int streak;
  final String? explanation;

  const AnswerResult({
    required this.correct,
    required this.correctOption,
    required this.correctText,
    required this.points,
    required this.score,
    required this.streak,
    this.explanation,
  });

  factory AnswerResult.fromJson(Map<String, dynamic> json) => AnswerResult(
        correct: json['correct'] as bool,
        correctOption: json['correct_option'] as int,
        correctText: json['correct_text'] as String,
        points: json['points'] as int,
        score: json['score'] as int,
        streak: json['streak'] as int,
        explanation: json['explanation'] as String?,
      );
}

/// Summary of POST /api/game/finish, used by the final result screen.
class GameResult {
  final String gameId;
  final int score;
  final int correct;
  final int wrong;
  final int total;
  final double accuracy;
  final int bestStreak;

  const GameResult({
    required this.gameId,
    required this.score,
    required this.correct,
    required this.wrong,
    required this.total,
    required this.accuracy,
    required this.bestStreak,
  });

  factory GameResult.fromJson(Map<String, dynamic> json) => GameResult(
        gameId: json['game_id'] as String,
        score: json['score'] as int,
        correct: json['correct'] as int,
        wrong: json['wrong'] as int,
        total: json['total'] as int,
        accuracy: (json['accuracy'] as num).toDouble(),
        bestStreak: json['best_streak'] as int,
      );
}