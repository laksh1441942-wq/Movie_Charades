/// Widget tests for the pieces that do not need a backend.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movieguess/models/game_result.dart';
import 'package:movieguess/models/question.dart';
import 'package:movieguess/screens/result_screen.dart';
import 'package:movieguess/services/game_controller.dart';
import 'package:movieguess/theme/app_theme.dart';
import 'package:movieguess/widgets/answer_button.dart';

void main() {
  group('Question model', () {
    test('parses the backend payload', () {
      final question = Question.fromJson({
        'question_id': 15,
        'dialogue_id': 5,
        'audio_url': '/static/audio/x.wav',
        'options': ['3 Idiots', 'Dangal', 'Chhichhore', 'PK'],
        'difficulty': 'medium',
        'category': 'bollywood',
        'question_number': 3,
        'total_questions': 10,
        'time_limit': 10,
      });

      expect(question.questionId, 15);
      expect(question.options, hasLength(4));
      expect(question.difficulty, 'medium');
      expect(question.timeLimit, 10);
    });

    test('has no field for the correct answer', () {
      // The backend must never send the answer before the player responds.
      final question = Question.fromJson({
        'question_id': 1,
        'dialogue_id': 1,
        'audio_url': '/a.wav',
        'options': ['A', 'B', 'C', 'D'],
        'difficulty': 'easy',
        'category': null,
        'question_number': 1,
        'total_questions': 10,
        'time_limit': 10,
      });

      expect(
        question.toString(),
        isNot(contains('correct')),
        reason: 'Question must not carry an answer key',
      );
    });

    test('progress reflects position in the game', () {
      final question = Question.fromJson({
        'question_id': 1,
        'dialogue_id': 1,
        'audio_url': '/a.wav',
        'options': ['A', 'B', 'C', 'D'],
        'difficulty': 'easy',
        'category': null,
        'question_number': 5,
        'total_questions': 10,
        'time_limit': 10,
      });

      expect(question.progress, 0.5);
    });
  });

  group('AnswerResult model', () {
    test('parses the graded answer', () {
      final result = AnswerResult.fromJson({
        'correct': true,
        'correct_option': 2,
        'correct_text': '3 Idiots',
        'points': 150,
        'score': 420,
        'streak': 3,
        'explanation': 'Bachpan ka dost...',
      });

      expect(result.correct, isTrue);
      expect(result.points, 150);
      expect(result.streak, 3);
    });
  });

  group('GameResult model', () {
    test('parses the finish summary', () {
      final result = GameResult.fromJson({
        'game_id': 'abc',
        'score': 1840,
        'correct': 8,
        'wrong': 2,
        'total': 10,
        'accuracy': 80.0,
        'best_streak': 5,
      });

      expect(result.score, 1840);
      expect(result.accuracy, 80.0);
      expect(result.correct + result.wrong, result.total);
    });
  });

  group('AnswerButton', () {
    testWidgets('shows the option letter and label', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: AnswerButton(label: '3 Idiots', index: 1, onTap: () {}),
          ),
        ),
      );

      expect(find.text('A'), findsOneWidget);
      expect(find.text('3 Idiots'), findsOneWidget);
    });

    testWidgets('is tappable while idle', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AnswerButton(label: 'Dangal', index: 2, onTap: () => tapped = true),
          ),
        ),
      );

      await tester.tap(find.text('Dangal'));
      expect(tapped, isTrue);
    });

    testWidgets('does not fire when disabled', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AnswerButton(
              label: 'Dangal',
              index: 2,
              state: AnswerState.correct,
              onTap: () => tapped = true,
            ),
          ),
        ),
      );

      await tester.tap(find.text('Dangal'));
      expect(tapped, isFalse);
    });
  });

  group('ResultSheet', () {
    testWidgets('shows points and the correct title for a right answer', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: ResultSheet(
              answer: AnswerResult.fromJson({
                'correct': true,
                'correct_option': 1,
                'correct_text': '3 Idiots',
                'points': 150,
                'score': 420,
                'streak': 3,
                'explanation': 'Bachpan ka dost...',
              }),
              onNext: () {},
            ),
          ),
        ),
      );

      expect(find.text('Correct!'), findsOneWidget);
      expect(find.text('+150 points'), findsOneWidget);
      expect(find.text('3 Idiots'), findsOneWidget);
    });

    testWidgets('hides the points on a wrong answer', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: ResultSheet(
              answer: AnswerResult.fromJson({
                'correct': false,
                'correct_option': 3,
                'correct_text': 'PK',
                'points': 0,
                'score': 120,
                'streak': 0,
                'explanation': null,
              }),
              onNext: () {},
            ),
          ),
        ),
      );

      expect(find.text('Wrong!'), findsOneWidget);
      expect(find.text('PK'), findsOneWidget);
      expect(find.textContaining('+0 points'), findsNothing);
    });

    testWidgets('shows See Results on the last question', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: ResultSheet(
              isLastQuestion: true,
              answer: AnswerResult.fromJson({
                'correct': true,
                'correct_option': 1,
                'correct_text': 'PK',
                'points': 100,
                'score': 900,
                'streak': 4,
                'explanation': null,
              }),
              onNext: () {},
            ),
          ),
        ),
      );

      expect(find.text('See Results'), findsOneWidget);
    });

    // Regression: the sheet used to overflow a 9/16-tall bottom sheet.
    testWidgets('fits a small screen without overflowing', (tester) async {
      tester.view.physicalSize = const Size(320, 568); // iPhone SE
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: ResultSheet(
              answer: AnswerResult.fromJson({
                'correct': false,
                'correct_option': 2,
                'correct_text': 'Interstellar',
                'points': 0,
                'score': 120,
                'streak': 0,
                'explanation': "Murphy's law is not a law, it's a warning.",
              }),
              onNext: () {},
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Next Question'), findsOneWidget);
    });
  });

  group('GameController', () {
    test('isGrading is true only while an answer is ungraded', () {
      final controller = GameController();
      addTearDown(controller.dispose);

      // Nothing submitted yet.
      expect(controller.isGrading, isFalse);

      controller.phase = GamePhase.answering;
      expect(controller.isGrading, isTrue, reason: 'no result yet');

      controller.lastAnswer = AnswerResult.fromJson({
        'correct': true,
        'correct_option': 1,
        'correct_text': 'Inception',
        'points': 100,
        'score': 100,
        'streak': 1,
        'explanation': null,
      });
      expect(controller.isGrading, isFalse, reason: 'result received');
    });
  });
}