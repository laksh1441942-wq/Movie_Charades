/// MovieGuess app entry point.
///
/// One [GameController] is created here and shared by every screen, so the
/// current game state survives navigation.
library;

import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'services/game_controller.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const MovieGuessApp());
}

class MovieGuessApp extends StatefulWidget {
  const MovieGuessApp({super.key});

  @override
  State<MovieGuessApp> createState() => _MovieGuessAppState();
}

class _MovieGuessAppState extends State<MovieGuessApp> {
  // One controller for the whole app, so a game survives screen changes.
  final GameController _game = GameController();

  @override
  void dispose() {
    _game.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MovieGuess',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      // The home screen pushes the game screen, because this build context sits
      // above the Navigator and cannot be used for navigation itself.
      home: HomeScreen(controller: _game),
    );
  }
}