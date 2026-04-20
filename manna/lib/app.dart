import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'services/bible_text_service.dart';
import 'services/note_service.dart';
import 'services/progress_service.dart';
import 'services/schedule_service.dart';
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
  });

  final ScheduleService scheduleService;
  final ProgressService progressService;
  final NoteService noteService;
  final BibleTextService bibleTextService;

  @override
  Widget build(BuildContext context) {
    // 1) MannaServices 로 InheritedWidget 공급 (화면 간 prop drilling 회피).
    // 2) MaterialApp 이 그 아래에서 라우트 트리 구성.
    // 3) MaterialApp.builder 로 전역 AppBackground 적용.
    return MannaServices(
      scheduleService: scheduleService,
      progressService: progressService,
      noteService: noteService,
      bibleTextService: bibleTextService,
      child: MaterialApp(
        title: '이룸교회 만나',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        builder: (context, child) => AppBackground(
          child: child ?? const SizedBox.shrink(),
        ),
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
    required super.child,
  });

  final ScheduleService scheduleService;
  final ProgressService progressService;
  final NoteService noteService;
  final BibleTextService bibleTextService;

  /// 하위 위젯에서 서비스 접근 — context 필요.
  /// `didChangeDependencies` 또는 `build` 내부에서 호출할 것 (initState 에서는
  /// InheritedWidget 조회가 금지).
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
      !identical(bibleTextService, oldWidget.bibleTextService);
}
