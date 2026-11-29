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
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF111A2B), AppColors.background],
            ),
          ),
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [AppColors.primary, Color(0xFFFF9E5E)],
                        ),
                        borderRadius: BorderRadius.circular(26),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.2),
                            blurRadius: 28,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.movie_filter_rounded,
                        size: 40,
                        color: AppColors.background,
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'THE MOVIE FRAME CHALLENGE',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.secondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'MovieGuess',
                      style: TextStyle(
                        fontSize: 42,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1.2,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'One still. One guess.\nHow many movies can you name?',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 17,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 26),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _startGame,
                        icon: const Icon(Icons.play_arrow_rounded, size: 25),
                        label: const Text('Play solo'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      '$questionCount frames · Beat your best score',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const MultiplayerLobbyScreen(),
                          ),
                        ),
                        icon: const Icon(Icons.groups_rounded, size: 21),
                        label: const Text('Play with friends'),
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const HowToPlayScreen(),
                        ),
                      ),
                      icon: const Icon(Icons.help_outline_rounded, size: 18),
                      label: const Text('How to play'),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 14,
                      ),
                      decoration: AppTheme.panelDecoration,
                      child: Row(
                        children: [
                          Expanded(
                            child: _Stat(
                              label: 'Frames per game',
                              value: '$questionCount',
                              accent: AppColors.secondary,
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 42,
                            color: AppColors.divider,
                          ),
                          Expanded(
                            child: _Stat(
                              label: 'Personal best',
                              value: _loading ? '—' : '$_bestScore',
                              accent: AppColors.primary,
                            ),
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
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
        ),
      ],
    );
  }
}
