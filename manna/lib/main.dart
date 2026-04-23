import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'app.dart';
import 'services/bible_text_service.dart';
import 'services/note_service.dart';
import 'services/progress_service.dart';
import 'services/schedule_service.dart';
import 'services/settings_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Hive 저장소 루트 경로 (web 은 IndexedDB).
  // path_provider 는 Flutter SDK 공백 경로에서 objective_c 빌드 훅이 실패해 제외.
  // Android/iOS 배포 시 SDK 경로 정리 후 path_provider 재도입 예정.
  if (!kIsWeb) {
    Hive.init(_resolveHiveRoot());
  }

  final scheduleService = ScheduleService();
  final progressService = ProgressService();
  final noteService = NoteService();
  final bibleTextService = BibleTextService();
  final settingsService = SettingsService();
  // Hive box 세 개 병렬 초기화.
  await Future.wait([
    progressService.load(),
    noteService.load(),
    settingsService.load(),
  ]);

  runApp(MannaApp(
    scheduleService: scheduleService,
    progressService: progressService,
    noteService: noteService,
    bibleTextService: bibleTextService,
    settingsService: settingsService,
  ));
}

/// 플랫폼별 앱 데이터 저장소 경로.
/// - Windows: %APPDATA%\manna
/// - macOS/Linux: $HOME/.manna
/// - 그 외: systemTemp/manna 고정 경로 fallback (createTempSync 금지)
String _resolveHiveRoot() {
  if (Platform.isWindows) {
    final appData = Platform.environment['APPDATA'];
    if (appData != null && appData.isNotEmpty) {
      final dir = Directory('$appData\\manna');
      dir.createSync(recursive: true);
      return dir.path;
    }
  }
  if (Platform.isMacOS || Platform.isLinux) {
    final home = Platform.environment['HOME'];
    if (home != null && home.isNotEmpty) {
      final dir = Directory('$home/.manna');
      dir.createSync(recursive: true);
      return dir.path;
    }
  }
  final dir = Directory('${Directory.systemTemp.path}/manna');
  dir.createSync(recursive: true);
  return dir.path;
}
