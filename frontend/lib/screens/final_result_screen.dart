/// Final screen after the last question: score, accuracy, best streak.
library;

import 'package:flutter/material.dart';

import '../services/game_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/game_scope.dart';
import 'game_screen.dart';

class FinalResultScreen extends StatelessWidget {
  final GameController controller;

  const FinalResultScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return GameScope(
      controller: controller,
      child: const _FinalResultView(),
    );
  }
}

class _FinalResultView extends StatelessWidget {
  const _FinalResultView();

  @override
  Widget build(BuildContext context) {
    final game = GameScope.of(context);
    final result = game.finalResult;

    if (result == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Game Complete')),
        body: const Center(child: CircularProgressIndicator(color: AppColors.primary)),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('🎬', style: TextStyle(fontSize: 56)),
                  const SizedBox(height: 10),
                  const Text(
                    'GAME COMPLETE',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 30),
                  _ScoreHero(score: result.score),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: _StatTile(
                          label: 'Accuracy',
                          value: '${result.accuracy.toStringAsFixed(0)}%',
                          icon: Icons.track_changes_rounded,
                          color: AppColors.correct,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _StatTile(
                          label: 'Best Streak',
                          value: '${result.bestStreak}',
                          icon: Icons.local_fire_department_rounded,
                          color: AppColors.secondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _StatTile(
                    label: 'Correct',
                    value: '${result.correct} / ${result.total}',
                    icon: Icons.check_circle_rounded,
                    color: AppColors.primary,
                  ),
                  const SizedBox(height: 34),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      // startGame clears finalResult, so this screen would sit
                      // on a spinner forever: swap in a real game screen.
                      onPressed: () {
                        game.startGame();
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (_) => GameScreen(controller: game),
                          ),
                        );
                      },
                      icon: const Icon(Icons.replay_rounded, size: 24),
                      label: const Text('Play Again'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst),
                      icon: const Icon(Icons.home_rounded, size: 20),
                      label: const Text('Home'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScoreHero extends StatelessWidget {
  final int score;

  const _ScoreHero({required this.score});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Text(
          'SCORE',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 2,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(height: 6),
        // Counts up so the number feels earned.
        TweenAnimationBuilder<int>(
          tween: IntTween(begin: 0, end: score),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          builder: (context, value, _) => Text(
            '$value',
            style: const TextStyle(
              fontSize: 64,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: AppTheme.panelDecoration,
      child: Row(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
                Text(label, style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}