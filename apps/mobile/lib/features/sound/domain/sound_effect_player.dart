import 'dart:async';

import 'package:audioplayers/audioplayers.dart';

abstract class SoundEffectPlayer {
  Future<void> playMove();

  Future<void> playCapture();

  void dispose();
}

class AssetSoundEffectPlayer implements SoundEffectPlayer {
  AssetSoundEffectPlayer({AudioPlayer? player})
    : _player = player ?? AudioPlayer();

  final AudioPlayer _player;

  @override
  Future<void> playMove() => _play('audio/move.wav');

  @override
  Future<void> playCapture() => _play('audio/capture.wav');

  Future<void> _play(String assetPath) async {
    await _player.stop();
    await _player.play(AssetSource(assetPath));
  }

  @override
  void dispose() {
    unawaited(_player.dispose());
  }
}
