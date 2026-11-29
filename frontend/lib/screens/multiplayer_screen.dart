/// Room-code multiplayer lobby, timed rounds, shared chat, and leaderboard.
library;

import 'package:flutter/material.dart';

import '../models/multiplayer_room.dart';
import '../services/api_service.dart';
import '../services/multiplayer_controller.dart';
import '../theme/app_theme.dart';

class MultiplayerLobbyScreen extends StatefulWidget {
  const MultiplayerLobbyScreen({super.key});

  @override
  State<MultiplayerLobbyScreen> createState() => _MultiplayerLobbyScreenState();
}

class _MultiplayerLobbyScreenState extends State<MultiplayerLobbyScreen> {
  final _nameController = TextEditingController();
  final _codeController = TextEditingController();
  final _api = ApiService();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _createRoom() async {
    await _enterRoom(() => _api.createRoom(_nameController.text));
  }

  Future<void> _joinRoom() async {
    await _enterRoom(
      () => _api.joinRoom(_codeController.text, _nameController.text),
    );
  }

  Future<void> _enterRoom(Future<RoomCredentials> Function() action) async {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final credentials = await action();
      if (!mounted) return;
      final controller = MultiplayerController(
        credentials: credentials,
        api: _api,
      );
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => MultiplayerRoomScreen(controller: controller),
        ),
      );
      controller.dispose();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Multiplayer')),
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Play together',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Create a room or join a friend with their room code.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textMuted),
                ),
                const SizedBox(height: 28),
                TextField(
                  controller: _nameController,
                  maxLength: 32,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Your player name',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: _busy ? null : _createRoom,
                  icon: const Icon(Icons.add_circle_outline),
                  label: const Text('Create room'),
                ),
                const SizedBox(height: 24),
                const Divider(),
                const SizedBox(height: 16),
                TextField(
                  controller: _codeController,
                  maxLength: 6,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Room code',
                    prefixIcon: Icon(Icons.key_outlined),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _joinRoom,
                  icon: const Icon(Icons.login),
                  label: const Text('Join room'),
                ),
                if (_busy) ...[
                  const SizedBox(height: 18),
                  const Center(child: CircularProgressIndicator()),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.wrong),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class MultiplayerRoomScreen extends StatefulWidget {
  final MultiplayerController controller;

  const MultiplayerRoomScreen({super.key, required this.controller});

  @override
  State<MultiplayerRoomScreen> createState() => _MultiplayerRoomScreenState();
}

class _MultiplayerRoomScreenState extends State<MultiplayerRoomScreen> {
  final _guessController = TextEditingController();

  MultiplayerController get game => widget.controller;

  @override
  void initState() {
    super.initState();
    game.startPolling();
  }

  @override
  void dispose() {
    _guessController.dispose();
    super.dispose();
  }

  Future<void> _submitGuess() async {
    final guess = _guessController.text.trim();
    if (guess.isEmpty) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (await game.submitGuess(guess)) _guessController.clear();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: game,
    builder: (context, _) {
      final state = game.state;
      return Scaffold(
        appBar: AppBar(
          title: Text('Room ${game.credentials.roomCode}'),
          actions: [
            IconButton(
              tooltip: 'Refresh room',
              onPressed: game.refresh,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: SafeArea(
          child: state == null ? _loadingOrError() : _roomBody(state),
        ),
      );
    },
  );

  Widget _loadingOrError() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          if (game.errorMessage != null) ...[
            const SizedBox(height: 16),
            Text(game.errorMessage!, textAlign: TextAlign.center),
            TextButton(onPressed: game.refresh, child: const Text('Retry')),
          ],
        ],
      ),
    ),
  );

  Widget _roomBody(MultiplayerRoomState state) {
    if (state.phase == 'waiting') return _lobby(state);
    if (state.phase == 'scoreboard') return _scoreboard(state);
    if (state.phase == 'finished') return _finalLeaderboard(state);
    return _activeRound(state);
  }

  Widget _lobby(MultiplayerRoomState state) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Share this room code',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textMuted),
            ),
            const SizedBox(height: 6),
            SelectableText(
              state.roomCode,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 42,
                fontWeight: FontWeight.w900,
                letterSpacing: 8,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Players (${state.players.length})',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            ...state.players.map(_playerTile),
            const SizedBox(height: 16),
            if (game.credentials.isHost)
              FilledButton(
                onPressed: game.isStarting || state.players.length < 2
                    ? null
                    : game.startRoom,
                child: game.isStarting
                    ? const CircularProgressIndicator()
                    : const Text('Start game'),
              )
            else
              const Text(
                'Waiting for the host to start…',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textMuted),
              ),
            if (state.players.length < 2)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'At least two players are needed.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textMuted),
                ),
              ),
            if (game.errorMessage != null) _errorText(game.errorMessage!),
          ],
        ),
      ),
    ),
  );

  Widget _activeRound(MultiplayerRoomState state) {
    final question = state.question;
    if (question == null) return _loadingOrError();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Picture ${state.roundNumber} / ${state.totalRounds}'),
              Text(
                '${state.timeRemaining}s',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: state.timeRemaining <= 10
                      ? AppColors.wrong
                      : AppColors.primary,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Image.network(
                ApiService.assetUrl(question.imageUrl),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const ColoredBox(
                  color: AppColors.surface,
                  child: Center(child: Text('Could not load this frame.')),
                ),
              ),
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.all(10),
          child: Text(
            'Guess in the shared chat. Fast correct guesses earn more.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textMuted),
          ),
        ),
        Expanded(child: _chat(state.chat)),
        if (game.guessFeedback != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Text(
              game.guessFeedback!,
              style: const TextStyle(color: AppColors.correct),
            ),
          ),
        if (game.errorMessage != null) _errorText(game.errorMessage!),
        _guessInput(),
      ],
    );
  }

  Widget _guessInput() => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
    child: Row(
      children: [
        Expanded(
          child: TextField(
            controller: _guessController,
            enabled: !game.hasGuessedCorrectly && !game.isSubmitting,
            maxLength: 255,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => _submitGuess(),
            decoration: InputDecoration(
              counterText: '',
              hintText: game.hasGuessedCorrectly
                  ? 'You got it!'
                  : 'Type a movie title',
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filled(
          onPressed: game.hasGuessedCorrectly || game.isSubmitting
              ? null
              : _submitGuess,
          icon: game.isSubmitting
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.send),
        ),
      ],
    ),
  );

  Widget _chat(List<RoomChatMessage> messages) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 12),
    padding: const EdgeInsets.all(10),
    decoration: AppTheme.panelDecoration,
    child: messages.isEmpty
        ? const Center(
            child: Text(
              'Guesses will appear here.',
              style: TextStyle(color: AppColors.textMuted),
            ),
          )
        : ListView.builder(
            itemCount: messages.length,
            itemBuilder: (context, index) {
              final message = messages[index];
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${message.playerName}: ',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(
                        text: message.text,
                        style: TextStyle(
                          color: message.isCorrect
                              ? AppColors.correct
                              : AppColors.textMuted,
                        ),
                      ),
                      if (message.isCorrect)
                        TextSpan(
                          text: '  +${message.pointsAwarded}',
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
  );

  Widget _scoreboard(MultiplayerRoomState state) => _scorePanel(
    title: 'Picture ${state.roundNumber} scores',
    subtitle: 'Correct movie: ${state.correctTitle ?? '—'}',
    players: state.roundScores,
    points: true,
    chat: state.chat,
  );

  Widget _finalLeaderboard(MultiplayerRoomState state) => _scorePanel(
    title: 'Final leaderboard',
    subtitle: 'Game complete',
    players: state.leaderboard,
    points: false,
    chat: state.chat,
  );

  Widget _scorePanel({
    required String title,
    required String subtitle,
    required List<RoomPlayer> players,
    required bool points,
    required List<RoomChatMessage> chat,
  }) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.primary, fontSize: 18),
            ),
            const SizedBox(height: 20),
            ...players.asMap().entries.map(
              (entry) => ListTile(
                leading: CircleAvatar(child: Text('${entry.key + 1}')),
                title: Text(entry.value.playerName),
                trailing: Text(
                  points
                      ? '+${entry.value.pointsThisRound}'
                      : '${entry.value.score} pts',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
            if (points) ...[
              const SizedBox(height: 12),
              const Text(
                'Next picture starts automatically.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textMuted),
              ),
              const SizedBox(height: 12),
              SizedBox(height: 180, child: _chat(chat)),
            ] else
              OutlinedButton(
                onPressed: () =>
                    Navigator.of(context).popUntil((route) => route.isFirst),
                child: const Text('Back to home'),
              ),
          ],
        ),
      ),
    ),
  );

  Widget _playerTile(RoomPlayer player) => ListTile(
    dense: true,
    leading: const Icon(Icons.person_outline),
    title: Text(player.playerName),
    trailing: player.isHost
        ? const Text('HOST', style: TextStyle(color: AppColors.primary))
        : null,
  );

  Widget _errorText(String message) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    child: Text(
      message,
      textAlign: TextAlign.center,
      style: const TextStyle(color: AppColors.wrong),
    ),
  );
}
