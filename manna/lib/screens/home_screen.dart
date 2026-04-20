import 'package:flutter/material.dart';
import '../models/schedule_day.dart';
import '../services/progress_service.dart';
import '../services/schedule_service.dart';
import '../widgets/day_view.dart';
import 'calendar_screen.dart';
import 'stats_screen.dart';

/// 홈 화면 — 오늘의 말씀 + reading 단위 체크.
///
/// MVP: 성경 본문 자체는 아직 탑재 전 (개역개정 저작권 허가 대기).
/// 우선 **읽을 범위 표시 + 체크 기능** 만 제공.
///
/// UI 본체는 [DayView] 위젯으로 추출되어 [DayDetailScreen] 과 공용.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.scheduleService,
    required this.progressService,
  });

  final ScheduleService scheduleService;
  final ProgressService progressService;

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
        oldWidget.progressService != widget.progressService) {
      _todayFuture = _resolveToday();
    }
  }

  Future<ScheduleDay?> _resolveToday() async {
    await widget.scheduleService.load();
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
      ),
    ));
    // 캘린더에서 돌아오면 홈 상태 갱신 (체크 반영).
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('만나'),
        actions: [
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
            child: DayView(
              scheduleDay: day,
              progressService: widget.progressService,
              year: DateTime.now().year,
              headerDate: DateTime.now(),
              isFuture: false,
            ),
          );
        },
      ),
    );
  }
}

/// 윤년 12/31 전용 감사 묵상일 화면 (MVP 간단 버전).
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
          const Text('스케줄을 불러오는 중 문제가 발생했어요.'),
          const SizedBox(height: 16),
          FilledButton(onPressed: onRetry, child: const Text('다시 시도')),
        ],
      ),
    );
  }
}
