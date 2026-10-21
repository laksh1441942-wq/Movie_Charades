/// Question model as sent by GET /api/game/question.
///
/// Note: there is deliberately no correct-answer field here. The backend only
/// reveals the answer after the player submits.
class Question {
  final int questionId;
  final int dialogueId;
  final String audioUrl;
  final List<String> options;
  final String difficulty;
  final String? category;
  final int questionNumber;
  final int totalQuestions;
  final int timeLimit;

  const Question({
    required this.questionId,
    required this.dialogueId,
    required this.audioUrl,
    required this.options,
    required this.difficulty,
    this.category,
    required this.questionNumber,
    required this.totalQuestions,
    required this.timeLimit,
  });

  factory Question.fromJson(Map<String, dynamic> json) => Question(
        questionId: json['question_id'] as int,
        dialogueId: json['dialogue_id'] as int,
        audioUrl: json['audio_url'] as String,
        options: (json['options'] as List<dynamic>).cast<String>(),
        difficulty: json['difficulty'] as String,
        category: json['category'] as String?,
        questionNumber: json['question_number'] as int,
        totalQuestions: json['total_questions'] as int,
        timeLimit: json['time_limit'] as int,
      );

  double get progress => totalQuestions == 0 ? 0 : questionNumber / totalQuestions;
}

/// Wrapper for GET /api/game/question.
class QuestionResponse {
  final Question? question;
  final bool hasNext;
  final String? message;

  const QuestionResponse({required this.question, required this.hasNext, this.message});

  factory QuestionResponse.fromJson(Map<String, dynamic> json) {
    final raw = json['question'];
    return QuestionResponse(
      question: raw == null ? null : Question.fromJson(raw as Map<String, dynamic>),
      hasNext: json['has_next'] as bool,
      message: json['message'] as String?,
    );
  }
}