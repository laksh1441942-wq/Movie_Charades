/// Audio playback wrapper around just_audio.
///
/// The widget layer only talks to this class, so swapping the audio package
/// later touches one file. Relative audio URLs are resolved against the
/// backend base URL.
library;

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import 'api_service.dart';

class AudioService {
  final AudioPlayer _player = AudioPlayer();

  Duration _duration = Duration.zero;
  bool _ready = false;

  /// True once the current clip has played all the way through.
  bool _hasFinished = false;

  /// Called on every tick so the UI can show a 00:08 style counter.
  void Function(Duration position, Duration duration)? onTick;

  AudioService() {
    _player.positionStream.listen((position) {
      onTick?.call(position, _duration);
    });
    _player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        _hasFinished = true;
        onTick?.call(_duration, _duration);
      }
    });
  }

  Duration get duration => _duration;
  bool get hasFinished => _hasFinished;

  /// Load a clip by absolute or backend-relative URL.
  /// A failed load is swallowed: the game stays playable without audio.
  Future<void> load(String audioUrl) async {
    // Tag this load so a slow response for a previous question is discarded.
    final generation = ++_generation;

    _hasFinished = false;
    _duration = Duration.zero;
    _ready = false;
    await _player.stop();
    onTick?.call(Duration.zero, Duration.zero);

    if (generation != _generation) return; // superseded while awaiting stop

    final url = audioUrl.startsWith('http') ? audioUrl : '${ApiService.baseUrl}$audioUrl';

    try {
      // setUrl returns null when the duration cannot be determined; playback
      // still works, we just show no timer.
      final duration = await _player.setUrl(url) ?? Duration.zero;
      if (generation != _generation) return; // superseded while loading
      _duration = duration;
      _ready = true;
    } catch (error) {
      if (generation != _generation) return; // superseded, not a real failure
      // A missing clip must not crash the game, so playback is skipped and the
      // player stays silent. Surfaced for debugging only.
      debugPrint('AudioService: could not load $url ($error)');
      _ready = false;
    }
  }

  /// Play from the start, or resume after a pause.
  Future<void> play() async {
    if (_ready) await _player.play();
  }

  /// Restart the clip from the beginning.
  Future<void> replay() async {
    await _player.seek(Duration.zero);
    _hasFinished = false;
    await play();
  }

  /// Ignore results from a clip that has since been replaced or torn down.
  int _generation = 0;

  Future<void> dispose() async {
    _generation++;
    _ready = false;
    await _player.dispose();
  }
}