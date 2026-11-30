/// Widget tests for the pieces that do not need a backend.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movieguess/models/game_result.dart';
import 'package:movieguess/models/multiplayer_room.dart';
import 'package:movieguess/models/question.dart';
import 'package:movieguess/screens/game_screen.dart';
import 'package:movieguess/screens/multiplayer_screen.dart';
import 'package:movieguess/screens/result_screen.dart';
import 'package:movieguess/services/api_service.dart';
import 'package:movieguess/services/game_controller.dart';
import 'package:movieguess/services/multiplayer_controller.dart';
import 'package:movieguess/theme/app_theme.dart';

void main() {
  group('Multiplayer lobby', () {
    testWidgets('create and join options fit a small screen', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.dark, home: const MultiplayerLobbyScreen()),
      );
      await tester.pump();

      expect(find.text('Bring your crew'), findsOneWidget);
      expect(find.text('Create room'), findsOneWidget);
      await tester.ensureVisible(find.text('Join room'));
      await tester.pump();
      expect(find.text('Join room'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Multiplayer chat', () {
    testWidgets('scrolls to the latest message when a new one arrives', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final api = _FakeMultiplayerApi(_roomStateWithMessages(12));
      final controller = MultiplayerController(
        credentials: const RoomCredentials(
          roomCode: 'ABC123',
          playerToken: 'token',
          playerName: 'Player',
          isHost: true,
        ),
        api: api,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: MultiplayerRoomScreen(controller: controller),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('_ _ _ _'), findsOneWidget);
      final scrollController = tester
          .widget<ListView>(find.byType(ListView))
          .controller!;
      expect(
        scrollController.position.pixels,
        closeTo(scrollController.position.maxScrollExtent, 1),
      );

      scrollController.jumpTo(0);
      await tester.pump();
      api.roomState = _roomStateWithMessages(13);
      await controller.refresh();
      await tester.pump();
      await tester.pumpAndSettle();

      expect(
        scrollController.position.pixels,
        closeTo(scrollController.position.maxScrollExtent, 1),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('Multiplayer room models', () {
    test('parses masked chat and round state', () {
      final state = MultiplayerRoomState.fromJson({
        'room_code': 'ABC123',
        'status': 'playing',
        'phase': 'playing',
        'players': [
          {
            'player_name': 'Host',
            'score': 300,
            'is_host': true,
            'points_this_round': 300,
          },
        ],
        'leaderboard': [
          {
            'player_name': 'Host',
            'score': 300,
            'is_host': true,
            'points_this_round': 0,
          },
        ],
        'round_number': 1,
        'total_rounds': 5,
        'question': {
          'frame_id': 9,
          'image_url': '/static/frames/opaque.png',
          'title_hint': '_   _ _ _ _ _ _',
          'license_name': 'CC0',
          'attribution': null,
          'source_url': null,
          'difficulty': 'easy',
          'category': null,
          'question_number': 1,
          'total_questions': 5,
          'time_limit': 0,
        },
        'time_remaining': 60,
        'chat': [
          {
            'player_name': 'Host',
            'text': 'Guessed correctly!',
            'is_correct': true,
            'points_awarded': 300,
            'created_at': '2026-01-01T00:00:00Z',
          },
        ],
        'correct_title': null,
        'round_scores': [
          {
            'player_name': 'Host',
            'score': 300,
            'is_host': true,
            'points_this_round': 300,
          },
        ],
      });

      expect(state.roomCode, 'ABC123');
      expect(state.timeRemaining, 60);
      expect(state.chat.single.text, 'Guessed correctly!');
      expect(state.correctTitle, isNull);
      expect(state.question?.frameId, 9);
      expect(state.question?.titleHint, '_   _ _ _ _ _ _');
    });
  });

  group('Question model', () {
    test('parses the backend payload', () {
      final question = Question.fromJson({
        'frame_id': 15,
        'image_url': '/static/frames/clue.jpg',
        'title_hint': '_ _ _ _',
        'license_name': 'CC BY 4.0',
        'attribution': 'Creator',
        'source_url': 'https://example.com/source',
        'difficulty': 'medium',
        'category': 'bollywood',
        'question_number': 3,
        'total_questions': 10,
        'time_limit': 10,
      });

      expect(question.frameId, 15);
      expect(question.imageUrl, '/static/frames/clue.jpg');
      expect(question.titleHint, '_ _ _ _');
      expect(question.difficulty, 'medium');
      expect(question.timeLimit, 10);
    });

    test('does not contain the movie title', () {
      final question = Question.fromJson({
        'frame_id': 1,
        'image_url': '/static/frames/opaque.jpg',
        'license_name': 'CC0',
        'difficulty': 'easy',
        'category': null,
        'question_number': 1,
        'total_questions': 10,
        'time_limit': 10,
      });

      expect(question.toString(), isNot(contains('The Secret Movie')));
    });

    test('progress reflects position in the game', () {
      final question = Question.fromJson({
        'frame_id': 1,
        'image_url': '/static/frames/opaque.jpg',
        'license_name': 'CC0',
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

  group('ResultSheet', () {
    testWidgets('shows points and the correct title for a right answer', (
      tester,
    ) async {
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

  group('Solo game feedback', () {
    for (final correct in [true, false]) {
      testWidgets(
        'shows ${correct ? 'correct' : 'incorrect'} feedback after submitting',
        (tester) async {
          final controller = GameController(
            api: _FakeGameApi(correct: correct),
          );
          addTearDown(controller.dispose);

          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.dark,
              home: GameScreen(controller: controller),
            ),
          );
          await tester.pumpAndSettle();

          await tester.enterText(find.byType(TextField), '3 Idiots');
          await tester.tap(find.text('Submit guess'));
          await tester.pumpAndSettle();

          expect(find.text(correct ? 'Correct!' : 'Wrong!'), findsOneWidget);
          expect(
            find.descendant(
              of: find.byType(ResultSheet),
              matching: find.text('3 Idiots'),
            ),
            findsOneWidget,
          );
          expect(
            find.text(correct ? 'That was it:' : 'Correct answer:'),
            findsOneWidget,
          );
          expect(find.text('See Result'), findsNothing);
          expect(find.text('View Answer'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  });
}

class _FakeGameApi extends ApiService {
  final bool correct;

  _FakeGameApi({required this.correct});

  @override
  Future<String> startGame() async => 'test-game';

  @override
  Future<QuestionResponse> getQuestion(String gameId) async =>
      const QuestionResponse(
        question: Question(
          frameId: 1,
          imageUrl: '/static/frames/demo.jpg',
          titleHint: '_   _ _ _ _ _ _',
          licenseName: 'Demo',
          difficulty: 'easy',
          questionNumber: 1,
          totalQuestions: 2,
          timeLimit: 0,
        ),
        hasNext: true,
      );

  @override
  Future<AnswerResult> submitAnswer({
    required String gameId,
    required int frameId,
    required String answer,
    required double responseTime,
  }) async => AnswerResult(
    correct: correct,
    correctText: '3 Idiots',
    points: correct ? 100 : 0,
    score: correct ? 100 : 0,
    streak: correct ? 1 : 0,
  );
}

class _FakeMultiplayerApi extends ApiService {
  MultiplayerRoomState roomState;

  _FakeMultiplayerApi(this.roomState);

  @override
  Future<MultiplayerRoomState> getRoomState(
    RoomCredentials credentials,
  ) async => roomState;
}

MultiplayerRoomState _roomStateWithMessages(int count) => MultiplayerRoomState(
  roomCode: 'ABC123',
  status: 'playing',
  phase: 'playing',
  players: const [],
  leaderboard: const [],
  roundNumber: 1,
  totalRounds: 5,
  question: const Question(
    frameId: 1,
    imageUrl: '/frame.png',
    titleHint: '_ _ _ _',
    licenseName: 'CC0',
    difficulty: 'easy',
    questionNumber: 1,
    totalQuestions: 5,
    timeLimit: 60,
  ),
  timeRemaining: 60,
  chat: List.generate(
    count,
    (index) => RoomChatMessage(
      playerName: 'Friend',
      text: index == count - 1 ? 'Newest guess $count' : 'Guess $index',
      isCorrect: false,
      pointsAwarded: 0,
    ),
  ),
  correctTitle: null,
  roundScores: const [],
);
