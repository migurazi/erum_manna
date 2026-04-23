import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'services/bible_text_service.dart';
import 'services/note_service.dart';
import 'services/progress_service.dart';
import 'services/schedule_service.dart';
import 'services/settings_service.dart';
import 'theme/app_theme.dart';
import 'widgets/app_background.dart';

/// 앱 루트 — MaterialApp + 전역 배경 + 서비스 공급자.
///
/// 기획서-3 §6 구조 준수: `app.dart` 는 앱 쉘(테마·라우팅·서비스 주입)만 담당.
/// `main.dart` 는 진입점 + 서비스 생성·로드에만 집중.
class MannaApp extends StatelessWidget {
  const MannaApp({
    super.key,
    required this.scheduleService,
    required this.progressService,
    required this.noteService,
    required this.bibleTextService,
    required this.settingsService,
  });

  final ScheduleService scheduleService;
  final ProgressService progressService;
  final NoteService noteService;
  final BibleTextService bibleTextService;
  final SettingsService settingsService;

  @override
  Widget build(BuildContext context) {
    return MannaServices(
      scheduleService: scheduleService,
      progressService: progressService,
      noteService: noteService,
      bibleTextService: bibleTextService,
      settingsService: settingsService,
      child: MaterialApp(
        title: '이룸교회 만나',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        // 1) AppBackground 로 전역 배경 렌더링.
        // 2) MediaQuery.textScaler 로 SettingsService.fontScale 실시간 반영.
        //    ListenableBuilder 가 설정 변경 시 자동 재빌드.
        builder: (context, child) {
          final services = MannaServices.of(context);
          return ListenableBuilder(
            listenable: services.settingsService,
            builder: (context, _) {
              return MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler:
                      TextScaler.linear(services.settingsService.fontScale),
                ),
                child: AppBackground(
                  child: child ?? const SizedBox.shrink(),
                ),
              );
            },
          );
        },
        home: const HomeScreen(),
      ),
    );
  }
}

/// 모든 서비스를 하위 트리에 제공하는 InheritedWidget.
///
/// 화면에서 `MannaServices.of(context)` 로 4개 서비스에 접근.
/// ChangeNotifier 자체는 services 가 직접 구현하므로, 구독/해제는 화면이
/// [didChangeDependencies] 에서 처리 (예: CalendarScreen, DayView 등).
class MannaServices extends InheritedWidget {
  const MannaServices({
    super.key,
    required this.scheduleService,
    required this.progressService,
    required this.noteService,
    required this.bibleTextService,
    required this.settingsService,
    required super.child,
  });

  final ScheduleService scheduleService;
  final ProgressService progressService;
  final NoteService noteService;
  final BibleTextService bibleTextService;
  final SettingsService settingsService;

  static MannaServices of(BuildContext context) {
    final result = context.dependOnInheritedWidgetOfExactType<MannaServices>();
    assert(
      result != null,
      'MannaServices 를 위젯 트리에서 찾을 수 없음. MannaApp 하위에서 호출하는지 확인.',
    );
    return result!;
  }

  @override
  bool updateShouldNotify(MannaServices oldWidget) =>
      !identical(scheduleService, oldWidget.scheduleService) ||
      !identical(progressService, oldWidget.progressService) ||
      !identical(noteService, oldWidget.noteService) ||
      !identical(bibleTextService, oldWidget.bibleTextService) ||
      !identical(settingsService, oldWidget.settingsService);
}
