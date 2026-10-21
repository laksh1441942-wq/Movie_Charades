/// Single place where the app talks to the FastAPI backend.
///
/// The backend URL comes from --dart-define so the same code runs against a
/// local server, a staging server or production without edits.
///
/// No API keys are ever sent from here: the Flutter app has no TMDB or
/// KinoCheck credentials.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/game_result.dart';
import '../models/movie.dart';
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

  final http.Client _client;

  ApiService({http.Client? client}) : _client = client ?? http.Client();

  Uri _uri(String path, [Map<String, dynamic>? query]) =>
      Uri.parse('$baseUrl$path').replace(
        queryParameters: query?.map((k, v) => MapEntry(k, '$v')),
      );

  /// Decode a response, turning error envelopes into [ApiException].
  Map<String, dynamic> _decode(http.Response response) {
    Map<String, dynamic> body = {};

    if (response.body.isNotEmpty) {
      try {
        body = jsonDecode(response.body) as Map<String, dynamic>;
      } on FormatException {
        throw ApiException('The server returned an unreadable response.', response.statusCode);
      }
    }

    if (response.statusCode >= 400) {
      throw ApiException(
        body['message'] as String? ?? 'Request failed (${response.statusCode})',
        response.statusCode,
      );
    }

    return body;
  }

  Future<Map<String, dynamic>> _get(String path, [Map<String, dynamic>? query]) async {
    try {
      return _decode(await _client.get(_uri(path, query)).timeout(const Duration(seconds: 15)));
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Cannot reach the server. Is the backend running?');
    }
  }

  Future<Map<String, dynamic>> _post(String path, [Map<String, dynamic>? body, Map<String, dynamic>? query]) async {
    try {
      final response = await _client
          .post(
            _uri(path, query),
            headers: const {'Content-Type': 'application/json'},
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
    final body = await _post('/api/game/start');
    return body['game_id'] as String;
  }

  /// GET /api/game/question
  Future<QuestionResponse> getQuestion(String gameId) async {
    final body = await _get('/api/game/question', {'game_id': gameId});
    return QuestionResponse.fromJson(body);
  }

  /// POST /api/game/answer
  Future<AnswerResult> submitAnswer({
    required String gameId,
    required int questionId,
    required int selectedOption,
    required double responseTime,
  }) async {
    final body = await _post(
      '/api/game/answer',
      {
        'question_id': questionId,
        'selected_option': selectedOption,
        'response_time': responseTime,
      },
      {'game_id': gameId},
    );
    return AnswerResult.fromJson(body);
  }

  /// POST /api/game/finish
  Future<GameResult> finishGame(String gameId) async {
    final body = await _post('/api/game/finish', {'game_id': gameId});
    return GameResult.fromJson(body);
  }

  /// GET /api/game/stats -> best score so far.
  Future<int> getBestScore() async {
    final body = await _get('/api/game/stats');
    return (body['best_score'] as num?)?.toInt() ?? 0;
  }

  // --- Movies ---

  Future<List<Movie>> listMovies({int limit = 50}) async {
    final body = await _get('/api/movies', {'limit': limit});
    return (body as List<dynamic>).map((m) => Movie.fromJson(m as Map<String, dynamic>)).toList();
  }

  Future<Movie> getMovie(int id) async {
    final body = await _get('/api/movies/$id');
    return Movie.fromJson(body);
  }

  Future<List<Movie>> searchMovies(String query) async {
    final body = await _get('/api/movies/search', {'q': query});
    final results = body['results'] as List<dynamic>;
    return results.map((m) => Movie.fromJson(m as Map<String, dynamic>)).toList();
  }
}