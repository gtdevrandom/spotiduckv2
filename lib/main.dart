import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'audio_handler.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  audioHandler = await AudioService.init(
    builder: SpotiDuckAudioHandler.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.spotiduck.audio',
      androidNotificationChannelName: 'Lecture audio',
      androidNotificationIcon: 'drawable/ic_stat_music_note',
      notificationColor: Color(0xFF65D6C4),
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: false,
    ),
  );
  runApp(const SpotiDuckApp());
}
