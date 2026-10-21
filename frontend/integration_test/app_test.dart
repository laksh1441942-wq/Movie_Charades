/// End-to-end test of the real player flow against a running backend.
///
/// Unlike test/widget_test.dart (pure UI, no network) this launches the app on
/// a device and taps through every screen, so it proves the whole Definition
/// of Done from the spec.
///
/// Start the backend first, then run:
///   cd backend && uvicorn app.main:app --reload
///   cd frontend && flutter test integration_test/app_test.dart
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:http/http.dart' as http;
import 'package:movieguess/main.dart';
import 'package:movieguess/screens/result_screen.dart';
import 'package:movieguess/services/api_service.dart';

/// pumpAndSettle returns as soon as no frame is scheduled, which happens while
/// an HTTP request is still in flight. Poll until the UI reflects the response.
Future<void> waitFor(
  WidgetTester tester,
  Finder finder, {
  int timeoutMs = 20000,
}) async {
  final deadline = DateTime.now().add(Duration(milliseconds: timeoutMs));
  while (DateTime.now().isBefore(deadline)) {
    if (finder.evaluate().isNotEmpty) return;
    await tester.pump(const Duration(milliseconds: 100));
  }
  fail('Timed out after ${timeoutMs}ms waiting for $finder');
}

/// Pump a fixed number of frames. Reliable where pumpAndSettle is not: right
/// after a tap the route push is still queued, so pumpAndSettle sees no
/// scheduled frame and returns before the sheet has animated in.
Future<void> pumpFrames(WidgetTester tester, [int frames = 30]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final response = await http
        .get(Uri.parse('${ApiService.baseUrl}/api/health'))
        .timeout(const Duration(seconds: 10));

    expect(
      response.statusCode,
      200,
      reason: 'Backend is not reachable at ${ApiService.baseUrl}.\n'
          'Start it with: cd backend && uvicorn app.main:app --reload',
    );
  });

  testWidgets('plays a full 10-question game from home to final screen', (tester) async {
    await tester.pumpWidget(const MovieGuessApp());
    await tester.pump();

    // --- Home ---
    await waitFor(tester, find.text('Start Game'));
    expect(find.text('MovieGuess'), findsOneWidget);
    expect(find.text('Start Game'), findsOneWidget);
    expect(find.text('How to Play'), findsOneWidget);

    // --- How to Play ---
    await tester.tap(find.text('How to Play'));
    await pumpFrames(tester);
    expect(find.text('Scoring'), findsOneWidget);
    await tester.pageBack();
    await pumpFrames(tester);

    // --- Start the game ---
    await tester.tap(find.text('Start Game'));
    await tester.pump();

    for (var questionNumber = 1; questionNumber <= 10; questionNumber++) {
      // Wait on the header, otherwise the previous question's body still matches.
      await waitFor(tester, find.text('Question $questionNumber / 10'));
      expect(
        find.text('Which movie is this from?'),
        findsOneWidget,
        reason: 'question $questionNumber body never rendered',
      );

      // Four options, lettered A-D.
      for (final letter in ['A', 'B', 'C', 'D']) {
        expect(find.text(letter), findsOneWidget, reason: 'option $letter missing');
      }

      // Always answer with option A.
      await tester.tap(find.text('A'));
      await tester.pump();

      // The options lock and the answer is revealed on the game screen.
      final primaryAction =
          questionNumber == 10 ? 'See Results' : 'See Result';
      await waitFor(tester, find.text(primaryAction));

      // The button stays disabled (spinner) until the backend grades the answer.
      final actionButton = find.widgetWithText(FilledButton, primaryAction);
      final deadline = DateTime.now().add(const Duration(seconds: 20));
      while (tester.widget<FilledButton>(actionButton).onPressed == null) {
        expect(DateTime.now().isBefore(deadline), isTrue,
            reason: 'answer $questionNumber was never graded');
        await tester.pump(const Duration(milliseconds: 100));
      }

      // Opening the result sheet shows the outcome and the correct movie.
      await tester.tap(find.text(primaryAction));
      await pumpFrames(tester);

      expect(
        find.text('Correct!').evaluate().isNotEmpty ||
            find.text('Wrong!').evaluate().isNotEmpty,
        isTrue,
        reason: 'no result shown for question $questionNumber',
      );
      expect(find.textContaining('Correct answer:').evaluate().isNotEmpty ||
          find.text('That was it:').evaluate().isNotEmpty, isTrue,
          reason: 'answer reveal missing for question $questionNumber');

      // Inside the sheet, the last question advances to the summary instead.
      // Scope to the sheet: the pinned bar behind it shows the same label.
      final sheetAction =
          questionNumber == 10 ? 'See Results' : 'Next Question';
      final inSheet = find.descendant(
        of: find.byType(ResultSheet),
        matching: find.text(sheetAction),
      );
      expect(inSheet, findsOneWidget,
          reason: 'missing "$sheetAction" in result sheet for question $questionNumber');
      await tester.tap(inSheet);
      await tester.pump();
    }

    // --- Final result ---
    await waitFor(tester, find.text('GAME COMPLETE'));
    expect(find.text('SCORE'), findsOneWidget);
    expect(find.text('Accuracy'), findsOneWidget);
    expect(find.text('Best Streak'), findsOneWidget);
    expect(find.text('Correct'), findsOneWidget);
    expect(find.text('Play Again'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);

    // --- Back to home ---
    await tester.tap(find.text('Home'));
    await pumpFrames(tester);
    expect(find.text('Start Game'), findsOneWidget);
  });

  testWidgets('Play Again from the summary starts a fresh game', (tester) async {
    await tester.pumpWidget(const MovieGuessApp());
    await tester.pump();

    await waitFor(tester, find.text('Start Game'));
    await tester.tap(find.text('Start Game'));
    await tester.pump();

    for (var questionNumber = 1; questionNumber <= 10; questionNumber++) {
      await waitFor(tester, find.text('Question $questionNumber / 10'));
      await tester.tap(find.text('A'));
      await tester.pump();

      final label = questionNumber == 10 ? 'See Results' : 'See Result';
      await waitFor(tester, find.text(label));
      await tester.tap(find.text(label));
      await pumpFrames(tester);

      final inSheet = find.descendant(
        of: find.byType(ResultSheet),
        matching: find.text(questionNumber == 10 ? 'See Results' : 'Next Question'),
      );
      await tester.tap(inSheet);
      await tester.pump();
    }

    await waitFor(tester, find.text('GAME COMPLETE'));
    await pumpFrames(tester);

    // Play Again must restart at question 1 with the score reset.
    await tester.tap(find.text('Play Again'));
    await tester.pump();
    await waitFor(tester, find.text('Question 1 / 10'));
    expect(find.text('GAME COMPLETE'), findsNothing);
    expect(find.text('0'), findsWidgets, reason: 'score should be reset to 0');
  });
}
