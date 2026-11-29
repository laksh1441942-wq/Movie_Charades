/// Single place where the app talks to the FastAPI backend.
///
/// The backend URL comes from --dart-define so the same code runs against a
/// local server, a staging server or production without edits.
///
/// The Flutter app has no private API credentials.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/game_result.dart';
import '../models/multiplayer_room.dart';
import '../models/question.dart';

/// Thrown for any API problem, with a message safe to show in the UI.
class ApiException implements Exception {
  final String message;
  final int? statusCode;

  ApiException(this.message, [this.statusCode]);

  @override
  String toString() => message;
}

class ApiService {
  /// Override at build time:
  ///   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8000',
  );

  static String assetUrl(String path) =>
      Uri.parse(baseUrl).resolve(path).toString();

  final http.Client _client;

  ApiService({http.Client? client}) : _client = client ?? http.Client();

  Uri _uri(String path, [Map<String, dynamic>? query]) => Uri.parse(
    '$baseUrl$path',
  ).replace(queryParameters: query?.map((k, v) => MapEntry(k, '$v')));

  /// Decode a response, turning error envelopes into [ApiException].
  dynamic _decode(http.Response response) {
    dynamic body = {};

    if (response.body.isNotEmpty) {
      try {
        body = jsonDecode(response.body);
      } on FormatException {
        throw ApiException(
          'The server returned an unreadable response.',
          response.statusCode,
        );
      }
    }

    if (response.statusCode >= 400) {
      final message = body is Map<String, dynamic> ? body['message'] : null;
      throw ApiException(
        message as String? ?? 'Request failed (${response.statusCode})',
        response.statusCode,
      );
    }

    return body;
  }

  Future<dynamic> _get(
    String path, [
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  ]) async {
    try {
      return _decode(
        await _client
            .get(_uri(path, query), headers: headers)
            .timeout(const Duration(seconds: 15)),
      );
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Cannot reach the server. Is the backend running?');
    }
  }

  Future<dynamic> _post(
    String path, [
    Map<String, dynamic>? body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  ]) async {
    try {
      final response = await _client
          .post(
            _uri(path, query),
            headers: {'Content-Type': 'application/json', ...?headers},
            body: jsonEncode(body ?? const {}),
          )
          .timeout(const Duration(seconds: 15));
      return _decode(response);
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Cannot reach the server. Is the backend running?');
    }
  }

  // --- Game ---

  /// POST /api/game/start -> game id.
  Future<String> startGame() async {
    final body = await _post('/api/game/start') as Map<String, dynamic>;
    return body['game_id'] as String;
  }

  /// GET /api/game/question
  Future<QuestionResponse> getQuestion(String gameId) async {
    final body =
        await _get('/api/game/question', {'game_id': gameId})
            as Map<String, dynamic>;
    return QuestionResponse.fromJson(body);
  }

  /// POST /api/game/answer
  Future<AnswerResult> submitAnswer({
    required String gameId,
    required int frameId,
    required String answer,
    required double responseTime,
  }) async {
    final body =
        await _post(
              '/api/game/answer',
              {
                'frame_id': frameId,
                'answer': answer,
                'response_time': responseTime,
              },
              {'game_id': gameId},
            )
            as Map<String, dynamic>;
    return AnswerResult.fromJson(body);
  }

  /// POST /api/game/finish
  Future<GameResult> finishGame(String gameId) async {
    final body =
        await _post('/api/game/finish', {'game_id': gameId})
            as Map<String, dynamic>;
    return GameResult.fromJson(body);
  }

  /// GET /api/game/stats -> best score so far.
  Future<int> getBestScore() async {
    final body = await _get('/api/game/stats') as Map<String, dynamic>;
    return (body['best_score'] as num?)?.toInt() ?? 0;
  }

  Future<RoomCredentials> createRoom(String playerName) async {
    final body =
        await _post('/api/multiplayer/rooms', {'player_name': playerName})
            as Map<String, dynamic>;
    return RoomCredentials.fromJson(body);
  }

  Future<RoomCredentials> joinRoom(String code, String playerName) async {
    final body =
        await _post(
              '/api/multiplayer/rooms/${code.trim().toUpperCase()}/join',
              {'player_name': playerName},
            )
            as Map<String, dynamic>;
    return RoomCredentials.fromJson(body);
  }

  Future<void> startRoom(RoomCredentials credentials) async {
    await _post('/api/multiplayer/rooms/${credentials.roomCode}/start', {
      'player_token': credentials.playerToken,
    });
  }

  Future<MultiplayerRoomState> getRoomState(RoomCredentials credentials) async {
    final body =
        await _get('/api/multiplayer/rooms/${credentials.roomCode}', null, {
              'X-Player-Token': credentials.playerToken,
            })
            as Map<String, dynamic>;
    return MultiplayerRoomState.fromJson(body);
  }

  Future<String> submitRoomGuess(
    RoomCredentials credentials,
    String guess,
  ) async {
    final body =
        await _post(
              '/api/multiplayer/rooms/${credentials.roomCode}/guesses',
              {'guess': guess},
              null,
              {'X-Player-Token': credentials.playerToken},
            )
            as Map<String, dynamic>;
    return body['message'] as String;
  }
}
