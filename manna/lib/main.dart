import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'screens/home_screen.dart';
import 'services/bible_text_service.dart';
import 'services/note_service.dart';
import 'services/progress_service.dart';
import 'services/schedule_service.dart';
import 'theme/app_theme.dart';
import 'widgets/app_background.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Hive 저장소 루트 경로.
  // hive_flutter + path_provider 조합은 Flutter 3.38 + 공백 포함 SDK 경로에서
  // objective_c 빌드 훅 실패를 유발해 제외. 플랫폼별로 OS 표준 앱 데이터
  // 경로를 직접 찾아 지정한다.
  if (!kIsWeb) {
    Hive.init(_resolveHiveRoot());
  }
  // Web 은 IndexedDB 사용 — Hive.init 경로 불필요.

  final scheduleService = ScheduleService();
  final progressService = ProgressService();
  final noteService = NoteService();
  final bibleTextService = BibleTextService();
  // Hive box 두 개는 병렬 초기화, BibleTextService 는 rootBundle 이라 앱 첫
  // 프레임 이후 lazy load 해도 무방 — 여기선 같이 받아 홈이 바로 사용하게.
  await Future.wait([progressService.load(), noteService.load()]);

  runApp(MannaApp(
    scheduleService: scheduleService,
    progressService: progressService,
    noteService: noteService,
    bibleTextService: bibleTextService,
  ));
}

/// 플랫폼별 앱 데이터 저장소 경로.
/// - Windows: %APPDATA%\manna
/// - macOS/Linux: $HOME/.manna
/// - Android/iOS: **path_provider 교체 필요 (TODO Phase 2)**.
///   현재는 systemTemp 하위 고정 서브디렉토리 사용 — createTempSync 를 쓰면
///   매 실행마다 새 디렉토리가 생겨 체크 기록이 전부 소실되므로 절대 사용 금지 (C-3).
///   고정 경로라도 OS 가 temp 를 청소하면 소실되므로 임시 조치.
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
  // 고정 경로 fallback — createTempSync 금지 (매 실행마다 새 디렉토리 생성).
  final dir = Directory('${Directory.systemTemp.path}/manna');
  dir.createSync(recursive: true);
  return dir.path;
}

class MannaApp extends StatelessWidget {
  const MannaApp({
    super.key,
    required this.scheduleService,
    required this.progressService,
    required this.noteService,
    required this.bibleTextService,
  });

  final ScheduleService scheduleService;
  final ProgressService progressService;
  final NoteService noteService;
  final BibleTextService bibleTextService;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '이룸교회 만나',
      // 디버그 빌드의 빨간 DEBUG 리본 제거 — AppBar 4번째 아이콘 가림.
      // 개발 중에도 깔끔한 UI 확인 가능. 릴리스 빌드에는 영향 없음.
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      // 모든 라우트 공통 배경 — 크림 그라데이션 + 은은한 점 텍스처.
      builder: (context, child) => AppBackground(
        child: child ?? const SizedBox.shrink(),
      ),
      home: HomeScreen(
        scheduleService: scheduleService,
        progressService: progressService,
        noteService: noteService,
        bibleTextService: bibleTextService,
      ),
    );
  }
}
