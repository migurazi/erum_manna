import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/schedule_day.dart';
import '../services/bible_text_service.dart';
import '../services/note_service.dart';
import '../services/progress_service.dart';
import '../services/schedule_service.dart';
import '../widgets/day_view.dart';
import 'calendar_screen.dart';
import 'notes_screen.dart';
import 'settings_screen.dart';
import 'stats_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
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
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<ScheduleDay?> _todayFuture;

  /// 설정에서 데이터 초기화 후 DayView 내부 캐시(_checked 등)를 강제 재생성하기
  /// 위한 키 생성용 카운터 (C-2). ValueKey 의 값이 바뀌면 Flutter 가 State 를
  /// 폐기하고 새 initState 를 호출해 캐시를 리로드한다.
  int _reloadTick = 0;

  @override
  void initState() {
    super.initState();
    _todayFuture = _resolveToday();
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scheduleService != widget.scheduleService ||
        oldWidget.progressService != widget.progressService ||
        oldWidget.noteService != widget.noteService) {
      _todayFuture = _resolveToday();
    }
  }

  Future<ScheduleDay?> _resolveToday() async {
    // schedule + bible text 병렬 로드 — 본문 JSON 크기 5MB 라 초기 지연 가림.
    await Future.wait([
      widget.scheduleService.load(),
      widget.bibleTextService.load(),
    ]);
    return widget.scheduleService.forToday(DateTime.now());
  }

  void _retry() {
    setState(() {
      _todayFuture = _resolveToday();
    });
  }

  Future<void> _openCalendar() async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => CalendarScreen(
        scheduleService: widget.scheduleService,
        progressService: widget.progressService,
        noteService: widget.noteService,
        bibleTextService: widget.bibleTextService,
      ),
    ));
    if (mounted) setState(() {});
  }

  Future<void> _openStats() async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => StatsScreen(
        scheduleService: widget.scheduleService,
        progressService: widget.progressService,
      ),
    ));
  }

  Future<void> _openNotes() async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => NotesScreen(
        scheduleService: widget.scheduleService,
        progressService: widget.progressService,
        noteService: widget.noteService,
        bibleTextService: widget.bibleTextService,
      ),
    ));
    if (mounted) setState(() {});
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SettingsScreen(
        progressService: widget.progressService,
        noteService: widget.noteService,
      ),
    ));
    // 설정에서 데이터 초기화했을 수 있음 — DayView 캐시 강제 리로드 (C-2).
    if (mounted) setState(() => _reloadTick++);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('이룸교회 만나'),
        actions: [
          IconButton(
            icon: const Icon(Icons.sticky_note_2_outlined),
            onPressed: _openNotes,
            tooltip: '메모',
          ),
          IconButton(
            icon: const Icon(Icons.bar_chart),
            onPressed: _openStats,
            tooltip: '통계',
          ),
          IconButton(
            icon: const Icon(Icons.calendar_month),
            onPressed: _openCalendar,
            tooltip: '캘린더',
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: _openSettings,
            tooltip: '설정',
          ),
        ],
      ),
      body: FutureBuilder<ScheduleDay?>(
        future: _todayFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            debugPrint('ScheduleService error: ${snapshot.error}');
            return _ErrorView(onRetry: _retry);
          }
          final day = snapshot.data;
          if (day == null) {
            return const Center(child: Text('오늘의 스케줄을 찾을 수 없습니다.'));
          }
          if (day.leapOnly) {
            return _LeapDayView(day: day);
          }
          // 본문 아래 "함께 묵상" 리소스 섹션 (홈 전용).
          // 저작권 표기는 설정 화면의 앱 정보 섹션으로 중앙화.
          return SingleChildScrollView(
            child: Column(
              children: [
                DayView(
                  // ValueKey 에 _reloadTick 포함 → 설정에서 초기화 후 State 폐기.
                  key: ValueKey('day_${day.day}_$_reloadTick'),
                  scheduleDay: day,
                  progressService: widget.progressService,
                  noteService: widget.noteService,
                  bibleTextService: widget.bibleTextService,
                  year: DateTime.now().year,
                  headerDate: DateTime.now(),
                  isFuture: false,
                ),
                const _MeditationResources(),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _LeapDayView extends StatelessWidget {
  const _LeapDayView({required this.day});

  final ScheduleDay day;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            day.title ?? '감사 묵상일',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 16),
          const Text(
            '1년의 만나 여정을 모두 마치셨습니다.\n오늘은 하루를 조용히 돌아보는 날입니다.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          ...day.readings.map((r) => Text(
                r.toDisplay(),
                style: Theme.of(context).textTheme.titleMedium,
              )),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('데이터를 불러오는 중 문제가 발생했어요.'),
          const SizedBox(height: 4),
          const Text(
            '(스케줄 또는 성경 본문 에셋 로드 실패)',
            style: TextStyle(color: Colors.black54, fontSize: 12),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: onRetry, child: const Text('다시 시도')),
        ],
      ),
    );
  }
}

// 저작권 표기는 SettingsScreen.앱 정보 섹션으로 이동.

/// 오늘 본문 아래 "함께 묵상" 리소스 — 홈 전용 (DayDetail 에는 노출하지 않음).
/// 통독 후 자연스럽게 묵상 콘텐츠로 이어지는 흐름.
class _MeditationResources extends StatelessWidget {
  const _MeditationResources();

  static const _youtubeUrl =
      'https://www.youtube.com/playlist?list=PL8C0g-lx4lsF9_uBJg6uIso5N_-IYy-pb';
  static const _cafeUrl = 'http://erum.cc/board_cWKo74';

  Future<void> _open(BuildContext context, String url) async {
    try {
      final ok =
          await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('링크를 열 수 없어요.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('링크를 열 수 없어요.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(),
          const SizedBox(height: 8),
          Text(
            '함께 묵상',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          _ResourceCard(
            icon: Icons.play_circle_outline,
            title: '유튜브 말씀묵상',
            subtitle: '이룸교회 만나 플레이리스트',
            onTap: () => _open(context, _youtubeUrl),
          ),
          const SizedBox(height: 8),
          _ResourceCard(
            icon: Icons.forum_outlined,
            title: '만나 카페 말씀묵상',
            subtitle: '이룸교회 게시판',
            onTap: () => _open(context, _cafeUrl),
          ),
        ],
      ),
    );
  }
}

class _ResourceCard extends StatelessWidget {
  const _ResourceCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.black12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const Icon(Icons.open_in_new, size: 16, color: Colors.black54),
          ],
        ),
      ),
    );
  }
}
