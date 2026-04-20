import 'package:flutter/material.dart';
import '../models/reading.dart';
import '../models/schedule_day.dart';
import '../services/progress_service.dart';
import '../services/schedule_service.dart';

/// 홈 화면 — 오늘의 말씀 + reading 단위 체크.
///
/// MVP: 성경 본문 자체는 아직 탑재 전 (개역개정 저작권 허가 대기).
/// 우선 **읽을 범위 표시 + 체크 기능** 만 제공.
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('만나')),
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
          return _TodayView(
            day: day,
            progressService: widget.progressService,
            year: DateTime.now().year,
          );
        },
      ),
    );
  }
}

/// 일반 일차용 오늘 읽기 표시 — 체크박스 포함.
class _TodayView extends StatefulWidget {
  const _TodayView({
    required this.day,
    required this.progressService,
    required this.year,
  });

  final ScheduleDay day;
  final ProgressService progressService;
  final int year;

  @override
  State<_TodayView> createState() => _TodayViewState();
}

class _TodayViewState extends State<_TodayView> {
  /// 체크 상태를 내부 캐시 — 탭 즉시 UI 반영용.
  /// (progressService 는 진실 원천이고 setState 때마다 재조회)
  late Map<String, bool> _checked;

  @override
  void initState() {
    super.initState();
    _reloadChecked();
  }

  void _reloadChecked() {
    _checked = {
      for (final r in widget.day.readings)
        _cacheKey(r): widget.progressService.isChecked(widget.year, widget.day.day, r),
    };
  }

  /// _TodayView 내부 캐시 전용 키.
  /// 한 화면 안에 동일 day 의 readings 만 들어오므로 year/day 를 생략한 축약형.
  /// **주의**: ProgressEntry.key (6세그먼트) 와 포맷이 **다르다**.
  /// 섞어 쓰면 안 된다 (C-2).
  String _cacheKey(Reading r) =>
      '${r.book}_${r.chapterStart}_${r.chapterEnd}_${r.verseStart ?? 0}';

  /// 체크 토글 — 낙관적 업데이트 (C-1).
  /// UI 를 즉시 갱신한 뒤 disk write. 실패 시 롤백.
  Future<void> _toggle(Reading r) async {
    final key = _cacheKey(r);
    final wasChecked = _checked[key] ?? false;

    setState(() {
      _checked[key] = !wasChecked;
    });

    try {
      if (wasChecked) {
        await widget.progressService.uncheck(widget.year, widget.day.day, r);
      } else {
        await widget.progressService.check(widget.year, widget.day.day, r);
      }
    } catch (e) {
      // 저장 실패 → UI 롤백 후 사용자에 알림.
      if (!mounted) return;
      setState(() {
        _checked[key] = wasChecked;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('체크 저장 중 문제가 발생했어요.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final day = widget.day;
    final now = DateTime.now();
    final dateLabel = '${now.year}년 ${now.month}월 ${now.day}일 ${day.weekday}요일';

    final checkedCount = _checked.values.where((v) => v).length;
    final totalCount = day.readings.length;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(dateLabel, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 4),
          Text(
            day.title != null ? '${day.day}일차 · ${day.title}' : '${day.day}일차',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Text('오늘의 만나', style: Theme.of(context).textTheme.titleLarge),
              const Spacer(),
              Text(
                '$checkedCount / $totalCount',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...day.readings.map((r) {
            final isChecked = _checked[_cacheKey(r)] ?? false;
            return CheckboxListTile(
              value: isChecked,
              onChanged: (_) => _toggle(r),
              title: Text(r.toDisplay()),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              dense: true,
            );
          }),
          const Spacer(),
          const Text(
            '개역개정 본문 탑재는 허가 수령 후 제공 예정',
            style: TextStyle(color: Colors.black54, fontSize: 12),
          ),
        ],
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
