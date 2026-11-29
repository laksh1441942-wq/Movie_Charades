/// Polls shared server state and submits multiplayer guesses.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/multiplayer_room.dart';
import 'api_service.dart';

class MultiplayerController extends ChangeNotifier {
  final ApiService _api;
  final RoomCredentials credentials;

  MultiplayerRoomState? state;
  String? errorMessage;
  String? guessFeedback;
  bool isStarting = false;
  bool isSubmitting = false;
  bool _refreshing = false;
  bool _disposed = false;
  Timer? _pollTimer;

  MultiplayerController({required this.credentials, ApiService? api})
    : _api = api ?? ApiService();

  bool get hasGuessedCorrectly =>
      state?.chat.any(
        (message) =>
            message.isCorrect && message.playerName == credentials.playerName,
      ) ??
      false;

  void startPolling() {
    refresh();
    _pollTimer = Timer.periodic(const Duration(seconds: 1), (_) => refresh());
  }

  Future<void> refresh() async {
    if (_refreshing || _disposed) return;
    _refreshing = true;
    try {
      state = await _api.getRoomState(credentials);
      errorMessage = null;
      if (state?.phase == 'finished') _pollTimer?.cancel();
      notifyListeners();
    } on ApiException catch (error) {
      errorMessage = error.message;
      notifyListeners();
    } finally {
      _refreshing = false;
    }
  }

  Future<void> startRoom() async {
    if (isStarting) return;
    isStarting = true;
    errorMessage = null;
    notifyListeners();
    try {
      await _api.startRoom(credentials);
      await refresh();
    } on ApiException catch (error) {
      errorMessage = error.message;
    } finally {
      isStarting = false;
      notifyListeners();
    }
  }

  Future<bool> submitGuess(String guess) async {
    if (isSubmitting || hasGuessedCorrectly) return false;
    isSubmitting = true;
    errorMessage = null;
    guessFeedback = null;
    notifyListeners();
    try {
      guessFeedback = await _api.submitRoomGuess(credentials, guess);
      await refresh();
      return true;
    } on ApiException catch (error) {
      errorMessage = error.message;
      return false;
    } finally {
      isSubmitting = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _pollTimer?.cancel();
    super.dispose();
  }
}
