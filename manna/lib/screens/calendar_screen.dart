import 'package:flutter/material.dart';
import '../app.dart';
import '../models/reading.dart';
import '../models/schedule_day.dart';
import '../services/progress_service.dart';
import '../services/schedule_service.dart';
import 'day_detail_screen.dart';

/// 캘린더 월별 그리드 — 기획서-3 §3-2.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key, this.initialMonth});

  final DateTime? initialMonth;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime _currentMonth;
  Future<void>? _loadFuture;

  /// 구독 중인 ProgressService — context 교체 감지용.
  ProgressService? _subscribedProgress;

  /// 월별 상태 캐시. 월이 바뀌거나 ProgressService 변경 시 재계산.
  Map<int, DayStatus> _statusCache = const {};

  @override
  void initState() {
    super.initState();
    final base = widget.initialMonth ?? DateTime.now();
    _currentMonth = DateTime(base.year, base.month, 1);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = MannaServices.of(context);
    _loadFuture ??= _initialize(services.scheduleService);
    _ensureProgressSubscription(services.progressService);
  }

  /// ProgressService 교체 (이론상 드묾) 감지 시 구독 재등록.
  void _ensureProgressSubscription(ProgressService svc) {
    if (_subscribedProgress == svc) return;
    _subscribedProgress?.removeListener(_onProgressChanged);
    svc.addListener(_onProgressChanged);
    _subscribedProgress = svc;
  }

  Future<void> _initialize(ScheduleService schedule) async {
    await schedule.load();
    _recomputeStatuses();
  }

  void _recomputeStatuses() {
    final services = MannaServices.of(context);
    final daysInMonth =
        DateUtils.getDaysInMonth(_currentMonth.year, _currentMonth.month);
    final today = DateTime.now();
    final cache = <int, DayStatus>{};
    for (int d = 1; d <= daysInMonth; d++) {
      final date = DateTime(_currentMonth.year, _currentMonth.month, d);
      final dayNum = ScheduleService.dayOfYearFor(date);
      final schedule = services.scheduleService.forDay(dayNum);
      final totalUnits = _totalChapterUnits(schedule);
      final checkedUnits = (schedule == null)
          ? 0
          : _checkedChapterUnits(
              services.progressService, date.year, dayNum, schedule.readings);
      cache[d] = computeDayStatus(
        date: date,
        schedule: schedule,
        totalUnits: totalUnits,
        checkedUnits: checkedUnits,
        today: today,
      );
    }
    _statusCache = cache;
  }

  /// schedule 의 총 장(unit) 수. verse 분할은 1 unit, 다중 장은 장 수.
  int _totalChapterUnits(ScheduleDay? schedule) {
    if (schedule == null) return 0;
    var sum = 0;
    for (final r in schedule.readings) {
      sum += r.hasVerseRange ? 1 : (r.chapterEnd - r.chapterStart + 1);
    }
    return sum;
  }

  int _checkedChapterUnits(
    ProgressService progress,
    int year,
    int day,
    List<Reading> readings,
  ) {
    var sum = 0;
    for (final r in readings) {
      if (r.hasVerseRange) {
        if (progress.isChecked(year, day, r)) sum++;
      } else {
        for (int c = r.chapterStart; c <= r.chapterEnd; c++) {
          final unit = Reading(book: r.book, chapterStart: c, chapterEnd: c);
          if (progress.isChecked(year, day, unit)) sum++;
        }
      }
    }
    return sum;
  }

  void _onProgressChanged() {
    if (!mounted) return;
    setState(_recomputeStatuses);
  }

  void _goPrevMonth() {
    setState(() {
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

  /// 오늘이 속한 달로 즉시 이동.
  void _goToday() {
    final now = DateTime.now();
    final target = DateTime(now.year, now.month, 1);
    if (target == _currentMonth) return; // 이미 해당 달.
    setState(() {
      _currentMonth = target;
      _recomputeStatuses();
    });
  }

  Future<void> _openDay(DateTime date) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => DayDetailScreen(date: date),
    ));
    // 상세에서 돌아오면 ChangeNotifier 가 _onProgressChanged 트리거 — 추가 작업 불필요.
  }

  @override
  void dispose() {
    _subscribedProgress?.removeListener(_onProgressChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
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
        actions: [
          IconButton(
            icon: const Icon(Icons.today_outlined),
            onPressed: _goToday,
            tooltip: '오늘',
          ),
        ],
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

  final DateTime month;
  final Map<int, DayStatus> statusCache;
  final void Function(DateTime date) onTapDate;

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
    final firstWeekday = DateTime(month.year, month.month, 1).weekday;
    final leadingEmpty = firstWeekday - 1;
    final today = DateTime.now();

    return LayoutBuilder(
      builder: (context, constraints) {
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
                child: Text(l, style: Theme.of(context).textTheme.bodySmall),
              ),
            ),
        ],
      ),
    );
  }
}

/// 날짜 상태 (기획서-3 §3-2).
enum DayStatus { complete, partial, none, future }

/// 체크 상태 계산 순수 함수 — 장 단위(chapter unit) 기준.
///
/// 별표(future) 의미: **미래 날짜인데 체크가 있음** → "미리 읽음" 강조.
/// 과거·오늘의 미체크는 none, 미래의 미체크도 none (시각 소음 회피).
DayStatus computeDayStatus({
  required DateTime date,
  required ScheduleDay? schedule,
  required int totalUnits,
  required int checkedUnits,
  required DateTime today,
}) {
  if (schedule == null || totalUnits == 0) return DayStatus.none;
  final todayDate = DateTime(today.year, today.month, today.day);
  final dateOnly = DateTime(date.year, date.month, date.day);
  final isFuture = dateOnly.isAfter(todayDate);

  if (isFuture) {
    // 미래 날짜: 체크 있으면 "미리 읽음" 별표, 없으면 아무 표시 없음.
    return checkedUnits > 0 ? DayStatus.future : DayStatus.none;
  }
  // 과거·오늘: 일반 진행 상태.
  if (checkedUnits == totalUnits) return DayStatus.complete;
  if (checkedUnits == 0) return DayStatus.none;
  return DayStatus.partial;
}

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
