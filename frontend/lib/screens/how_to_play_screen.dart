/// How to Play screen: short rules and the scoring breakdown.
library;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class HowToPlayScreen extends StatelessWidget {
  const HowToPlayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('How to Play')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  _Step(
                    emoji: '🎧',
                    title: 'Listen',
                    body: 'Press play on the audio clue. You can replay it as often as you like.',
                  ),
                  _Step(
                    emoji: '🎯',
                    title: 'Guess',
                    body: 'Pick the movie you think the clip is from before the timer runs out.',
                  ),
                  _Step(
                    emoji: '⚡',
                    title: 'Answer fast',
                    body: 'Faster answers earn more points, so do not overthink it.',
                  ),
                  _Step(
                    emoji: '🔥',
                    title: 'Build a streak',
                    body: 'Correct answers in a row unlock a score bonus.',
                  ),
                  SizedBox(height: 8),
                  _ScoringCard(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  final String emoji;
  final String title;
  final String body;

  const _Step({required this.emoji, required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 26)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.45,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScoringCard extends StatelessWidget {
  const _ScoringCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Text(
            'Scoring',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          SizedBox(height: 12),
          _Row(label: 'Base score', value: '100 points'),
          _Row(label: 'Each second left', value: '+10 points'),
          _Row(label: 'Easy / Medium', value: '1.0x / 1.5x'),
          _Row(label: 'Hard / Expert', value: '2.0x / 3.0x'),
          _Row(label: 'Streak of 3 / 5 / 10', value: '+10% / +25% / +50%'),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final String label;
  final String value;

  const _Row({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: AppColors.textMuted, fontSize: 14)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
        ],
      ),
    );
  }
}