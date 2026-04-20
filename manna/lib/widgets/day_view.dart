import 'package:flutter/material.dart';
import '../models/reading.dart';
import '../models/schedule_day.dart';
import '../services/progress_service.dart';

/// 특정 연·일차의 읽기 목록을 체크박스와 함께 표시하는 재사용 위젯.
///
/// 홈(오늘) 과 DayDetail(임의 날짜) 에서 공용으로 사용.
/// 기획서-3 §3-1 본문 중심 UI 의 핵심 컴포넌트.
///
/// **소급/사전 체크 정책**: 과거·미래 날짜 모두 체크 허용. 배지로 구분 표시
/// (기획서-3 §3-2 · 스트릭은 "어느 시점이든 체크됨" 기준 §3-3).
class DayView extends StatefulWidget {
  const DayView({
    super.key,
    required this.scheduleDay,
    required this.progressService,
    required this.year,
    this.headerDate,
    this.isFuture = false,
  });

  final ScheduleDay scheduleDay;
  final ProgressService progressService;
  final int year;

  /// 헤더에 표시할 날짜 (null 이면 scheduleDay.dateMmdd 만 표시).
  final DateTime? headerDate;

  /// 미래 날짜 여부. true 면 "미리 읽음" 배지 표시 (기획서-3 §3-2).
  final bool isFuture;

  @override
  State<DayView> createState() => _DayViewState();
}

class _DayViewState extends State<DayView> {
  /// reading 별 체크 상태 캐시. progressService 와 동기 상태 유지.
  late Map<String, bool> _checked;

  @override
  void initState() {
    super.initState();
    _reloadChecked();
  }

  @override
  void didUpdateWidget(covariant DayView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 날짜·연도·스케줄 교체 시 캐시 재로드.
    if (oldWidget.scheduleDay.day != widget.scheduleDay.day ||
        oldWidget.year != widget.year ||
        oldWidget.progressService != widget.progressService) {
      _reloadChecked();
    }
  }

  void _reloadChecked() {
    _checked = {
      for (final r in widget.scheduleDay.readings)
        _cacheKey(r):
            widget.progressService.isChecked(widget.year, widget.scheduleDay.day, r),
    };
  }

  /// DayView 내부 전용 축약 키 — year/day 생략.
  /// ProgressEntry.key (6세그먼트) 와 **다름**. 섞어 쓰지 말 것.
  String _cacheKey(Reading r) =>
      '${r.book}_${r.chapterStart}_${r.chapterEnd}_${r.verseStart ?? 0}';

  /// 체크 토글 — 낙관적 업데이트.
  Future<void> _toggle(Reading r) async {
    final key = _cacheKey(r);
    final wasChecked = _checked[key] ?? false;

    setState(() {
      _checked[key] = !wasChecked;
    });

    try {
      if (wasChecked) {
        await widget.progressService
            .uncheck(widget.year, widget.scheduleDay.day, r);
      } else {
        await widget.progressService
            .check(widget.year, widget.scheduleDay.day, r);
      }
    } catch (e) {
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
    final day = widget.scheduleDay;
    final checkedCount = _checked.values.where((v) => v).length;
    final totalCount = day.readings.length;

    final dateLabel = widget.headerDate != null
        ? '${widget.headerDate!.year}년 ${widget.headerDate!.month}월 ${widget.headerDate!.day}일 ${day.weekday}요일'
        : '${day.dateMmdd} (${day.weekday})';

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(dateLabel, style: Theme.of(context).textTheme.bodyMedium),
              if (widget.isFuture) ...[
                const SizedBox(width: 8),
                const _FutureBadge(),
              ],
            ],
          ),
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
        ],
      ),
    );
  }
}

class _FutureBadge extends StatelessWidget {
  const _FutureBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.amber.shade100,
        borderRadius: BorderRadius.circular(4),
      ),
      child: const Text(
        '미리 읽음',
        style: TextStyle(fontSize: 11, color: Colors.black87),
      ),
    );
  }
}
