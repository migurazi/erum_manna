import 'package:flutter/material.dart';
import '../app.dart';
import '../models/schedule_day.dart';
import '../services/schedule_service.dart';
import '../widgets/day_view.dart';

/// 임의 날짜 상세 — 캘린더에서 셀 탭 진입.
///
/// **중요**: schedule.json 은 연도 무관 day 인덱스 — 2025-04-19 와 2026-04-19 본문 동일.
/// year 는 ProgressEntry·Note 의 격리 키로만 사용.
class DayDetailScreen extends StatefulWidget {
  const DayDetailScreen({super.key, required this.date});

  final DateTime date;

  @override
  State<DayDetailScreen> createState() => _DayDetailScreenState();
}

class _DayDetailScreenState extends State<DayDetailScreen> {
  Future<ScheduleDay?>? _scheduleFuture;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scheduleFuture ??= _resolve();
  }

  Future<ScheduleDay?> _resolve() async {
    final services = MannaServices.of(context);
    final dayNum = ScheduleService.dayOfYearFor(widget.date);
    await Future.wait([
      services.scheduleService.load(),
      services.bibleTextService.load(),
    ]);
    return services.scheduleService.forDay(dayNum);
  }

  bool get _isFuture {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final d = DateTime(widget.date.year, widget.date.month, widget.date.day);
    return d.isAfter(today);
  }

  @override
  Widget build(BuildContext context) {
    final services = MannaServices.of(context);
    final title =
        '${widget.date.year}년 ${widget.date.month}월 ${widget.date.day}일';

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          // 2-depth 이상 진입(NotesScreen → DayDetail 등) 시 홈 바로 귀환 편의.
          IconButton(
            icon: const Icon(Icons.home_outlined),
            tooltip: '홈',
            onPressed: () =>
                Navigator.of(context).popUntil((route) => route.isFirst),
          ),
        ],
      ),
      body: FutureBuilder<ScheduleDay?>(
        future: _scheduleFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final schedule = snapshot.data;
          if (schedule == null) {
            return const Center(child: Text('해당 날짜의 스케줄이 없습니다.'));
          }
          return SingleChildScrollView(
            child: DayView(
              scheduleDay: schedule,
              progressService: services.progressService,
              noteService: services.noteService,
              bibleTextService: services.bibleTextService,
              year: widget.date.year,
              headerDate: widget.date,
              isFuture: _isFuture,
            ),
          );
        },
      ),
    );
  }
}
