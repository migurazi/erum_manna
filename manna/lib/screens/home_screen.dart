import 'package:flutter/material.dart';
import '../models/schedule_day.dart';
import '../services/schedule_service.dart';

/// 홈 화면 — 오늘의 말씀.
///
/// MVP: 성경 본문 자체는 아직 탑재 전 (개역개정 저작권 허가 대기).
/// 우선 **읽을 범위만** 표시하고 "읽었어요" 체크는 차후 구현.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.scheduleService});

  final ScheduleService scheduleService;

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

  /// 외부에서 scheduleService 인스턴스가 교체된 경우 Future 를 재생성.
  /// (M-1: 의존성 교체 시 stale Future 방지)
  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scheduleService != widget.scheduleService) {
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
            // M-3: 사용자 친화적 메시지 + 재시도. 원시 에러는 debugPrint.
            debugPrint('ScheduleService error: ${snapshot.error}');
            return _ErrorView(onRetry: _retry);
          }
          final day = snapshot.data;
          if (day == null) {
            return const Center(child: Text('오늘의 스케줄을 찾을 수 없습니다.'));
          }
          // C-2: 윤년 감사 묵상일 분기
          if (day.leapOnly) {
            return _LeapDayView(day: day);
          }
          return _TodayView(day: day);
        },
      ),
    );
  }
}

/// 일반 일차용 오늘 읽기 표시.
class _TodayView extends StatelessWidget {
  const _TodayView({required this.day});

  final ScheduleDay day;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final dateLabel = '${now.year}년 ${now.month}월 ${now.day}일 ${day.weekday}요일';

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
          Text('오늘의 만나', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          ...day.readings.map((r) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  '· ${r.toDisplay()}',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              )),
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
///
/// 기획서 §6 의 leap_day_screen.dart 를 Phase 1 에서는 별도 파일 대신
/// home_screen 안의 분기로 최소 구현. Phase 2 에서 전용 화면 분리 예정.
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

/// 에셋 로드 실패 시 재시도 UI (M-3).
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
