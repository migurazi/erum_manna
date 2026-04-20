import 'package:flutter/material.dart';
import '../models/schedule_day.dart';
import '../services/bible_text_service.dart';
import '../services/note_service.dart';
import '../services/progress_service.dart';
import '../services/schedule_service.dart';
import '../widgets/day_view.dart';
import 'calendar_screen.dart';
import 'notes_screen.dart';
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
          return SingleChildScrollView(
            child: Column(
              children: [
                DayView(
                  scheduleDay: day,
                  progressService: widget.progressService,
                  noteService: widget.noteService,
                  bibleTextService: widget.bibleTextService,
                  year: DateTime.now().year,
                  headerDate: DateTime.now(),
                  isFuture: false,
                ),
                const _CopyrightFooter(),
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

/// 저작권 표기 — 홈 하단에 단 한 번 노출 (M-3).
class _CopyrightFooter extends StatelessWidget {
  const _CopyrightFooter();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(bottom: 24),
      child: Text(
        '본문: 개역한글판 1938 · 공개 도메인',
        style: TextStyle(color: Colors.black45, fontSize: 11),
      ),
    );
  }
}
