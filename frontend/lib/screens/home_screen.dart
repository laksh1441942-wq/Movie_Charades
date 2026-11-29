/// Home screen: title, Start Game, How to Play and the best score.
library;

import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/game_controller.dart';
import '../theme/app_theme.dart';
import 'game_screen.dart';
import 'how_to_play_screen.dart';
import 'multiplayer_screen.dart';

class HomeScreen extends StatefulWidget {
  final GameController controller;

  const HomeScreen({super.key, required this.controller});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _bestScore = 0;
  bool _loading = true;

  /// Mirrors QUESTIONS_PER_GAME on the backend.
  static const int questionCount = 10;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    try {
      final api = ApiService();
      final stats = await api.getBestScore();
      if (!mounted) return;
      setState(() {
        _bestScore = stats;
        _loading = false;
      });
    } catch (_) {
      // The home screen still works without the best score.
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _startGame() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GameScreen(controller: widget.controller),
      ),
    );
    if (mounted) _loadStats(); // best score may have changed
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: ConstrainedBox(
              // Keeps the layout readable on tablets.
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('🎬', style: TextStyle(fontSize: 64)),
                  const SizedBox(height: 12),
                  const Text(
                    'MovieGuess',
                    style: TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Look closely.\nGuess the movie.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      height: 1.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textMuted.withValues(alpha: 0.95),
                    ),
                  ),
                  const SizedBox(height: 36),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _startGame,
                      icon: const Icon(Icons.play_arrow_rounded, size: 26),
                      label: const Text('Start Game'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const MultiplayerLobbyScreen(),
                        ),
                      ),
                      icon: const Icon(Icons.groups_outlined, size: 20),
                      label: const Text('Play with Friends'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const HowToPlayScreen(),
                        ),
                      ),
                      icon: const Icon(Icons.help_outline_rounded, size: 20),
                      label: const Text('How to Play'),
                    ),
                  ),
                  const SizedBox(height: 32),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 18,
                    ),
                    decoration: AppTheme.panelDecoration,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _Stat(
                          label: 'Max frames per game',
                          value: '$questionCount',
                        ),
                        Container(
                          width: 1,
                          height: 34,
                          color: AppColors.divider,
                        ),
                        _Stat(
                          label: 'Best Score',
                          value: _loading ? '—' : '$_bestScore',
                          accent: AppColors.primary,
                        ),
                      ],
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

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final Color? accent;

  const _Stat({required this.label, required this.value, this.accent});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: accent ?? AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
        ),
      ],
    );
  }
}
