import 'package:flutter/material.dart';
import '../models/schedule_day.dart';
import '../services/bible_text_service.dart';
import '../services/note_service.dart';
import '../services/progress_service.dart';
import '../services/schedule_service.dart';
import 'day_detail_screen.dart';

/// 캘린더 월별 그리드 — 기획서-3 §3-2.
///
/// 각 날짜 셀에 체크 상태 표시:
/// - 완료 · 부분 · 미완 · 미래(미리 읽음)
/// - 셀 탭 → [DayDetailScreen] 로 이동
///
/// **암묵적 의존**: ProgressService 는 Hive 동기 조회를 보장한다고 가정.
/// 비동기 DB 로 교체 시 상태 갱신 전략도 함께 개편 필요 (M-2).
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({
    super.key,
    required this.scheduleService,
    required this.progressService,
    required this.noteService,
    required this.bibleTextService,
    DateTime? initialMonth,
  }) : _initialMonth = initialMonth;

  final ScheduleService scheduleService;
  final ProgressService progressService;
  final NoteService noteService;
  final BibleTextService bibleTextService;
  final DateTime? _initialMonth;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime _currentMonth;
  late Future<void> _loadFuture;

  /// 월별 상태 캐시. 월이 바뀌거나 ProgressService 변경 시 재계산.
  Map<int, DayStatus> _statusCache = const {};

  @override
  void initState() {
    super.initState();
    final base = widget._initialMonth ?? DateTime.now();
    _currentMonth = DateTime(base.year, base.month, 1);
    _loadFuture = _initialize();
    // 체크 기록 변경 시 현재 달 상태 캐시 재계산.
    widget.progressService.addListener(_onProgressChanged);
  }

  @override
  void dispose() {
    widget.progressService.removeListener(_onProgressChanged);
    super.dispose();
  }

  void _onProgressChanged() {
    if (!mounted) return;
    setState(_recomputeStatuses);
  }

  Future<void> _initialize() async {
    await widget.scheduleService.load();
    _recomputeStatuses();
  }

  void _recomputeStatuses() {
    final daysInMonth =
        DateUtils.getDaysInMonth(_currentMonth.year, _currentMonth.month);
    final today = DateTime.now();
    final cache = <int, DayStatus>{};
    for (int d = 1; d <= daysInMonth; d++) {
      final date = DateTime(_currentMonth.year, _currentMonth.month, d);
      final dayNum = ScheduleService.dayOfYearFor(date);
      final schedule = widget.scheduleService.forDay(dayNum);
      final checked = (schedule == null)
          ? 0
          : widget.progressService.checkedCountForDay(
              date.year,
              dayNum,
              schedule.readings,
            );
      cache[d] = computeDayStatus(
        date: date,
        schedule: schedule,
        checkedCount: checked,
        today: today,
      );
    }
    _statusCache = cache;
  }

  void _goPrevMonth() {
    setState(() {
      // DateTime 의 자동 overflow 처리로 1월 → 전년 12월 자연 지원.
      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month - 1, 1);
      _recomputeStatuses();
    });
  }

  void _goNextMonth() {
    setState(() {
      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month + 1, 1);
      _recomputeStatuses();
    });
  }

  Future<void> _openDay(DateTime date) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => DayDetailScreen(
        date: date,
        scheduleService: widget.scheduleService,
        progressService: widget.progressService,
        noteService: widget.noteService,
        bibleTextService: widget.bibleTextService,
      ),
    ));
    // 상세에서 돌아오면 상태 캐시 재계산 (체크 반영).
    if (mounted) {
      setState(() {
        _recomputeStatuses();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        // leading 은 자동 back 버튼 유지 (M-4).
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left),
              onPressed: _goPrevMonth,
              tooltip: '이전 월',
            ),
            Text('${_currentMonth.year}년 ${_currentMonth.month}월'),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              onPressed: _goNextMonth,
              tooltip: '다음 월',
            ),
          ],
        ),
        centerTitle: true,
      ),
      body: FutureBuilder<void>(
        future: _loadFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          return _CalendarGrid(
            month: _currentMonth,
            statusCache: _statusCache,
            onTapDate: _openDay,
          );
        },
      ),
    );
  }
}

class _CalendarGrid extends StatelessWidget {
  const _CalendarGrid({
    required this.month,
    required this.statusCache,
    required this.onTapDate,
  });

  final DateTime month; // day=1
  final Map<int, DayStatus> statusCache;
  final void Function(DateTime date) onTapDate;

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
    // weekday(1=월, 7=일). 월요일 시작 그리드.
    final firstWeekday = DateTime(month.year, month.month, 1).weekday;
    final leadingEmpty = firstWeekday - 1;
    final today = DateTime.now();

    return LayoutBuilder(
      builder: (context, constraints) {
        // 소형 화면 overflow 방지용 동적 비율 (L-4).
        final cellWidth = constraints.maxWidth / 7;
        final ratio = (cellWidth / 60).clamp(0.7, 1.0);

        return Column(
          children: [
            const _WeekdayHeader(),
            const Divider(height: 1),
            Expanded(
              child: GridView.builder(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  childAspectRatio: ratio,
                ),
                itemCount: leadingEmpty + daysInMonth,
                itemBuilder: (context, idx) {
                  if (idx < leadingEmpty) return const SizedBox.shrink();
                  final dayNum = idx - leadingEmpty + 1;
                  final date = DateTime(month.year, month.month, dayNum);
                  final status = statusCache[dayNum] ?? DayStatus.none;
                  final isToday = DateUtils.isSameDay(date, today);
                  return _DayCell(
                    date: date,
                    status: status,
                    isToday: isToday,
                    onTap: () => onTapDate(date),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _WeekdayHeader extends StatelessWidget {
  const _WeekdayHeader();

  @override
  Widget build(BuildContext context) {
    const labels = ['월', '화', '수', '목', '금', '토', '일'];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          for (final l in labels)
            Expanded(
              child: Center(
                child: Text(
                  l,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 날짜 상태 (기획서-3 §3-2).
enum DayStatus { complete, partial, none, future }

/// 체크 상태 계산 순수 함수 — 테스트 가능하도록 UI 에서 분리.
/// _DayCell 과 _CalendarScreenState 모두 이 함수를 호출해 단일 진실 원천 유지.
DayStatus computeDayStatus({
  required DateTime date,
  required ScheduleDay? schedule,
  required int checkedCount,
  required DateTime today,
}) {
  if (schedule == null) return DayStatus.none;
  final total = schedule.readings.length;
  final todayDate = DateTime(today.year, today.month, today.day);
  final dateOnly = DateTime(date.year, date.month, date.day);
  final isFuture = dateOnly.isAfter(todayDate);

  if (checkedCount == total && total > 0) return DayStatus.complete;
  if (checkedCount == 0) return isFuture ? DayStatus.future : DayStatus.none;
  return DayStatus.partial;
}

/// 날짜 셀 — 아이콘 + 숫자. 상태 계산은 캐시에서 받음 (M-3).
class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.status,
    required this.isToday,
    required this.onTap,
  });

  final DateTime date;
  final DayStatus status;
  final bool isToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    Widget? statusIcon;
    switch (status) {
      case DayStatus.complete:
        statusIcon = const Icon(Icons.check_circle, size: 14, color: Colors.green);
        break;
      case DayStatus.partial:
        statusIcon = const Icon(Icons.radio_button_unchecked, size: 14, color: Colors.orange);
        break;
      case DayStatus.future:
        statusIcon = const Icon(Icons.star, size: 14, color: Colors.amber);
        break;
      case DayStatus.none:
        statusIcon = null;
    }

    final bgColor = isToday
        ? Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.4)
        : null;

    return InkWell(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: bgColor,
          border: Border.all(color: Colors.black12),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${date.day}',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
                  ),
            ),
            const SizedBox(height: 4),
            SizedBox(height: 14, child: statusIcon ?? const SizedBox.shrink()),
          ],
        ),
      ),
    );
  }
}
