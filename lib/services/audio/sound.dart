import 'package:flutter/services.dart';
import '../storage/settings.dart';

class Sound {
  Sound(this.settings);
  final Settings settings;
  static const channel = MethodChannel('com.games.ulartangga/audio');
  bool game = false;
  bool foreground = true, ad = false, voice = false;
  bool get audible => foreground && !ad;
  Future<void> _call(String method, Object data) async {
    try {
      await channel.invokeMethod<void>(method, data);
    } on PlatformException {
      /* Audio opsional. */
    } on MissingPluginException {
      /* Tes widget. */
    }
  }

  void sync() => _call('sync', {
    'music': audible && settings.music,
    'game': game,
    'voice': audible && voice,
    'effects': audible && settings.effects,
  });
  void play(String effect) {
    if (audible && settings.effects) _call('play', effect);
  }
}
