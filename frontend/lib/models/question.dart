/// A random movie-frame clue returned by GET /api/game/question.
class Question {
  final int frameId;
  final String imageUrl;
  final String? titleHint;
  final String licenseName;
  final String? attribution;
  final String? sourceUrl;
  final String difficulty;
  final String? category;
  final int questionNumber;
  final int totalQuestions;
  final int timeLimit;

  const Question({
    required this.frameId,
    required this.imageUrl,
    this.titleHint,
    required this.licenseName,
    this.attribution,
    this.sourceUrl,
    required this.difficulty,
    this.category,
    required this.questionNumber,
    required this.totalQuestions,
    required this.timeLimit,
  });

  factory Question.fromJson(Map<String, dynamic> json) => Question(
        frameId: json['frame_id'] as int,
        imageUrl: json['image_url'] as String,
        titleHint: json['title_hint'] as String?,
        licenseName: json['license_name'] as String,
        attribution: json['attribution'] as String?,
        sourceUrl: json['source_url'] as String?,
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
