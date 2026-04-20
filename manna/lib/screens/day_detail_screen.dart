import 'package:flutter/material.dart';
import '../models/schedule_day.dart';
import '../services/bible_text_service.dart';
import '../services/note_service.dart';
import '../services/progress_service.dart';
import '../services/schedule_service.dart';
import '../widgets/day_view.dart';

/// 임의 날짜의 상세 화면 (캘린더에서 셀 탭 시 진입).
///
/// **중요 제약**: schedule.json 은 **연도 무관 day 인덱스**를 사용.
/// 즉 2025-04-19 day 109 와 2026-04-19 day 109 의 읽기 본문은 **동일**.
/// 해(year) 는 체크 기록·메모 를 연도별 격리하는 용도로만 쓰임.
class DayDetailScreen extends StatefulWidget {
  const DayDetailScreen({
    super.key,
    required this.date,
    required this.scheduleService,
    required this.progressService,
    required this.noteService,
    required this.bibleTextService,
  });

  final DateTime date;
  final ScheduleService scheduleService;
  final ProgressService progressService;
  final NoteService noteService;
  final BibleTextService bibleTextService;

  @override
  State<DayDetailScreen> createState() => _DayDetailScreenState();
}

class _DayDetailScreenState extends State<DayDetailScreen> {
  late final Future<ScheduleDay?> _scheduleFuture;

  @override
  void initState() {
    super.initState();
    final dayNum = ScheduleService.dayOfYearFor(widget.date);
    _scheduleFuture = _resolve(dayNum);
  }

  Future<ScheduleDay?> _resolve(int dayNum) async {
    await Future.wait([
      widget.scheduleService.load(),
      widget.bibleTextService.load(),
    ]);
    return widget.scheduleService.forDay(dayNum);
  }

  bool get _isFuture {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final d = DateTime(widget.date.year, widget.date.month, widget.date.day);
    return d.isAfter(today);
  }

  @override
  Widget build(BuildContext context) {
    final title =
        '${widget.date.year}년 ${widget.date.month}월 ${widget.date.day}일';

    return Scaffold(
      appBar: AppBar(title: Text(title)),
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
              progressService: widget.progressService,
              noteService: widget.noteService,
              bibleTextService: widget.bibleTextService,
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
