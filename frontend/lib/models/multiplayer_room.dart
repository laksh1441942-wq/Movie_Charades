/// API models for room-based multiplayer games.
library;

import 'question.dart';

class RoomCredentials {
  final String roomCode;
  final String playerToken;
  final String playerName;
  final bool isHost;

  const RoomCredentials({
    required this.roomCode,
    required this.playerToken,
    required this.playerName,
    required this.isHost,
  });

  factory RoomCredentials.fromJson(Map<String, dynamic> json) =>
      RoomCredentials(
        roomCode: json['room_code'] as String,
        playerToken: json['player_token'] as String,
        playerName: json['player_name'] as String,
        isHost: json['is_host'] as bool,
      );
}

class RoomPlayer {
  final String playerName;
  final int score;
  final bool isHost;
  final int pointsThisRound;

  const RoomPlayer({
    required this.playerName,
    required this.score,
    required this.isHost,
    required this.pointsThisRound,
  });

  factory RoomPlayer.fromJson(Map<String, dynamic> json) => RoomPlayer(
    playerName: json['player_name'] as String,
    score: (json['score'] as num).toInt(),
    isHost: json['is_host'] as bool,
    pointsThisRound: (json['points_this_round'] as num? ?? 0).toInt(),
  );
}

class RoomChatMessage {
  final String playerName;
  final String text;
  final bool isCorrect;
  final int pointsAwarded;

  const RoomChatMessage({
    required this.playerName,
    required this.text,
    required this.isCorrect,
    required this.pointsAwarded,
  });

  factory RoomChatMessage.fromJson(Map<String, dynamic> json) =>
      RoomChatMessage(
        playerName: json['player_name'] as String,
        text: json['text'] as String,
        isCorrect: json['is_correct'] as bool,
        pointsAwarded: (json['points_awarded'] as num).toInt(),
      );
}

class MultiplayerRoomState {
  final String roomCode;
  final String status;
  final String phase;
  final List<RoomPlayer> players;
  final List<RoomPlayer> leaderboard;
  final int roundNumber;
  final int totalRounds;
  final Question? question;
  final int timeRemaining;
  final List<RoomChatMessage> chat;
  final String? correctTitle;
  final List<RoomPlayer> roundScores;

  const MultiplayerRoomState({
    required this.roomCode,
    required this.status,
    required this.phase,
    required this.players,
    required this.leaderboard,
    required this.roundNumber,
    required this.totalRounds,
    required this.question,
    required this.timeRemaining,
    required this.chat,
    required this.correctTitle,
    required this.roundScores,
  });

  factory MultiplayerRoomState.fromJson(Map<String, dynamic> json) {
    List<RoomPlayer> players(String key) => (json[key] as List<dynamic>)
        .map((item) => RoomPlayer.fromJson(item as Map<String, dynamic>))
        .toList();

    final questionJson = json['question'] as Map<String, dynamic>?;
    return MultiplayerRoomState(
      roomCode: json['room_code'] as String,
      status: json['status'] as String,
      phase: json['phase'] as String,
      players: players('players'),
      leaderboard: players('leaderboard'),
      roundNumber: (json['round_number'] as num).toInt(),
      totalRounds: (json['total_rounds'] as num).toInt(),
      question: questionJson == null ? null : Question.fromJson(questionJson),
      timeRemaining: (json['time_remaining'] as num).toInt(),
      chat: (json['chat'] as List<dynamic>)
          .map((item) => RoomChatMessage.fromJson(item as Map<String, dynamic>))
          .toList(),
      correctTitle: json['correct_title'] as String?,
      roundScores: players('round_scores'),
    );
  }
}
