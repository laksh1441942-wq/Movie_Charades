/// Room-code multiplayer lobby, timed rounds, shared chat, and leaderboard.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  child: Container(
                    width: 64,
                    height: 64,
                    alignment: Alignment.center,
                    margin: const EdgeInsets.only(bottom: 18),
                    decoration: BoxDecoration(
                      color: AppColors.secondary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: AppColors.secondary.withValues(alpha: 0.28),
                      ),
                    ),
                    child: const Icon(
                      Icons.groups_rounded,
                      color: AppColors.secondary,
                      size: 32,
                    ),
                  ),
                ),
                const Text(
                  'Bring your crew',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Race your friends to name each movie. Create a room or join with a code.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 15,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 26),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: AppTheme.panelDecoration,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _SectionHeading(
                        number: '01',
                        title: 'Create a room',
                        subtitle: 'You’ll get a code to share with friends.',
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _nameController,
                        enabled: !_busy,
                        maxLength: 32,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          counterText: '',
                          labelText: 'Your player name',
                          hintText: 'Enter a name',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _busy ? null : _createRoom,
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Create room'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: AppTheme.panelDecoration,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _SectionHeading(
                        number: '02',
                        title: 'Join a room',
                        subtitle: 'Enter the code your friend shared.',
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _codeController,
                        enabled: !_busy,
                        maxLength: 6,
                        textCapitalization: TextCapitalization.characters,
                        textInputAction: TextInputAction.done,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp('[A-Za-z0-9]'),
                          ),
                        ],
                        onSubmitted: (_) => _joinRoom(),
                        decoration: const InputDecoration(
                          counterText: '',
                          labelText: 'Room code',
                          hintText: 'e.g. ABC123',
                          prefixIcon: Icon(Icons.key_outlined),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : _joinRoom,
                          icon: const Icon(Icons.login_rounded),
                          label: const Text('Join room'),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_busy) ...[
                  const SizedBox(height: 20),
                  const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.wrong.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.wrong.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.wrong),
                    ),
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

class _SectionHeading extends StatelessWidget {
  final String number;
  final String title;
  final String subtitle;

  const _SectionHeading({
    required this.number,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          number,
          style: const TextStyle(
            color: AppColors.primary,
            fontSize: 12,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 13,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    ],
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
  final _chatScrollController = ScrollController();
  List<RoomChatMessage>? _lastChatMessages;

  MultiplayerController get game => widget.controller;

  @override
  void initState() {
    super.initState();
    game.startPolling();
  }

  @override
  void dispose() {
    _guessController.dispose();
    _chatScrollController.dispose();
    super.dispose();
  }

  void _scrollToLatestMessage(List<RoomChatMessage> messages) {
    final previousMessages = _lastChatMessages;
    final hasChanged =
        previousMessages == null ||
        previousMessages.length != messages.length ||
        List.generate(messages.length, (index) {
          final previous = previousMessages[index];
          final current = messages[index];
          return previous.playerName != current.playerName ||
              previous.text != current.text ||
              previous.isCorrect != current.isCorrect ||
              previous.pointsAwarded != current.pointsAwarded;
        }).any((changed) => changed);
    if (!hasChanged) return;

    _lastChatMessages = List.of(messages);
    if (messages.isEmpty) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _animateChatToLatest();
    });
  }

  Future<void> _animateChatToLatest() async {
    while (mounted && _chatScrollController.hasClients) {
      final position = _chatScrollController.position;
      if (!position.hasContentDimensions ||
          position.maxScrollExtent - position.pixels <= 1) {
        return;
      }
      await _chatScrollController.animateTo(
        _chatScrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _copyRoomCode() async {
    try {
      await Clipboard.setData(ClipboardData(text: game.credentials.roomCode));
    } on PlatformException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not copy the room code.')),
      );
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Room code copied.')));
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
      if (state != null) _scrollToLatestMessage(state.chat);
      return Scaffold(
        appBar: AppBar(
          title: Text('Room ${game.credentials.roomCode}'),
          actions: [
            IconButton(
              tooltip: 'Copy room code',
              onPressed: _copyRoomCode,
              icon: const Icon(Icons.copy_rounded),
            ),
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
    final timerColor = state.timeRemaining <= 10
        ? AppColors.wrong
        : AppColors.primary;
    final timerProgress = (state.timeRemaining / 60).clamp(0.0, 1.0).toDouble();
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 560;
        final frameHeight = compact
            ? 128.0
            : (constraints.maxWidth * 0.56).clamp(160.0, 360.0).toDouble();
        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 760,
              minHeight: constraints.maxHeight,
              maxHeight: constraints.maxHeight,
            ),
            child: Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(16, compact ? 6 : 10, 16, 10),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.secondary.withValues(
                                alpha: 0.12,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'ROUND ${state.roundNumber} / ${state.totalRounds}',
                              style: const TextStyle(
                                color: AppColors.secondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.7,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: timerColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.timer_outlined,
                                  size: 18,
                                  color: timerColor,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  '${state.timeRemaining}s',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    color: timerColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: timerProgress,
                          minHeight: 5,
                          backgroundColor: AppColors.surfaceHigh,
                          valueColor: AlwaysStoppedAnimation(timerColor),
                        ),
                      ),
                    ],
                  ),
                ),
                if (question.titleHint != null)
                  Padding(
                    padding: EdgeInsets.fromLTRB(16, compact ? 4 : 8, 16, 8),
                    child: Text(
                      question.titleHint!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: AppTheme.panelDecoration,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: SizedBox(
                        height: frameHeight,
                        width: double.infinity,
                        child: Image.network(
                          ApiService.assetUrl(question.imageUrl),
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const ColoredBox(
                            color: AppColors.surfaceHigh,
                            child: Center(
                              child: Text(
                                'Could not load this frame.',
                                style: TextStyle(color: AppColors.textMuted),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: compact ? 5 : 10,
                  ),
                  child: const Text(
                    'Guess in the shared chat. Fast correct guesses earn more.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                ),
                Expanded(child: _chat(state.chat)),
                if (game.guessFeedback != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    child: Text(
                      game.guessFeedback!,
                      style: const TextStyle(color: AppColors.correct),
                    ),
                  ),
                if (game.errorMessage != null) _errorText(game.errorMessage!),
                _guessInput(),
              ],
            ),
          ),
        );
      },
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
    padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
    decoration: AppTheme.panelDecoration,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(
              Icons.forum_outlined,
              color: AppColors.secondary,
              size: 18,
            ),
            const SizedBox(width: 8),
            const Text(
              'Live guesses',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const Spacer(),
            Text(
              '${messages.length}',
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: messages.isEmpty
              ? const Center(
                  child: Text(
                    'Guesses will appear here.',
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                )
              : ListView.builder(
                  controller: _chatScrollController,
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[index];
                    final isMe =
                        message.playerName == game.credentials.playerName;
                    final bubbleColor = message.isCorrect
                        ? AppColors.correct.withValues(alpha: 0.12)
                        : isMe
                        ? AppColors.secondary.withValues(alpha: 0.1)
                        : AppColors.surfaceHigh;
                    return Align(
                      alignment: isMe
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 360),
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: bubbleColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: message.isCorrect
                                ? AppColors.correct.withValues(alpha: 0.3)
                                : AppColors.divider,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isMe ? 'YOU' : message.playerName,
                              style: TextStyle(
                                color: message.isCorrect
                                    ? AppColors.correct
                                    : AppColors.textMuted,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.7,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              message.text,
                              style: TextStyle(
                                color: message.isCorrect
                                    ? AppColors.correct
                                    : AppColors.textPrimary,
                                fontWeight: message.isCorrect
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                            if (message.isCorrect)
                              Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Text(
                                  '+${message.pointsAwarded} points',
                                  style: const TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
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
            Align(
              child: Container(
                width: 58,
                height: 58,
                alignment: Alignment.center,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(
                  points
                      ? Icons.emoji_events_outlined
                      : Icons.workspace_premium,
                  color: AppColors.primary,
                  size: 30,
                ),
              ),
            ),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.primary, fontSize: 18),
            ),
            const SizedBox(height: 20),
            ...players.asMap().entries.map((entry) {
              final rankColor = switch (entry.key) {
                0 => AppColors.primary,
                1 => AppColors.secondary,
                2 => AppColors.tertiary,
                _ => AppColors.textMuted,
              };
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.divider),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 17,
                      backgroundColor: rankColor.withValues(alpha: 0.15),
                      child: Text(
                        '${entry.key + 1}',
                        style: TextStyle(
                          color: rankColor,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        entry.value.playerName,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      points
                          ? '+${entry.value.pointsThisRound}'
                          : '${entry.value.score}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        color: AppColors.primary,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Text(
                      'pts',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              );
            }),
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

  Widget _playerTile(RoomPlayer player) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: AppColors.surfaceHigh,
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: AppColors.divider),
    ),
    child: Row(
      children: [
        const Icon(
          Icons.person_outline_rounded,
          color: AppColors.secondary,
          size: 20,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            player.playerName,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        if (player.isHost)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(7),
            ),
            child: const Text(
              'HOST',
              style: TextStyle(
                color: AppColors.primary,
                fontSize: 10,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.6,
              ),
            ),
          ),
      ],
    ),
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
