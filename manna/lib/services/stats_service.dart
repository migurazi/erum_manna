import 'package:flutter/material.dart' show DateUtils;
import '../models/book_meta.dart';
import '../models/progress_entry.dart';
import 'progress_service.dart';
import 'schedule_service.dart';

/// 통계 집계 — 기획서-3 §3-3.
///
/// 모든 계산은 **순수 함수**. UI 없이 테스트 가능.
/// ScheduleService / ProgressService 가 이미 로드된 상태 전제.
class StatsService {
  const StatsService({
    required this.scheduleService,
    required this.progressService,
  });

  final ScheduleService scheduleService;
  final ProgressService progressService;

  // ──────────────────────────────────────────────────────────────────────
  // 단일 진입점 — UI 에서 build 당 1회만 호출 (C-1).
  // ──────────────────────────────────────────────────────────────────────

  /// 한 번의 Hive 스캔으로 모든 통계를 계산. UI 에서 rebuild 시 반복 호출
  /// 되지 않도록 상위에서 결과를 보관.
  StatsSnapshot computeAll(int year, DateTime today) {
    // allEntriesForYear 를 한 번만 호출하고 파생 계산은 로컬 변수로 수행.
    final entries = progressService.allEntriesForYear(year);
    final chaptersByBook = _buildChaptersByBook(entries);
    final distinctCount = _countDistinctChapters(chaptersByBook);
    final completedBooks = _resolveCompletedBooks(chaptersByBook);
    final streak = _computeStreak(year, today);
    final monthly = _computeMonthlyRate(year, today);

    return StatsSnapshot(
      year: year,
      totalChaptersRead: distinctCount,
      yearlyProgressRate:
          distinctCount / BookMeta.totalBibleChapters,
      currentStreak: streak,
      monthlyCompletionRate: monthly,
      completedBooks: completedBooks,
    );
  }

  // ──────────────────────────────────────────────────────────────────────
  // 개별 접근자 (테스트·특수 경우용 — UI 에서는 computeAll 권장).
  // ──────────────────────────────────────────────────────────────────────

  double yearlyProgressRate(int year) {
    final entries = progressService.allEntriesForYear(year);
    final map = _buildChaptersByBook(entries);
    return _countDistinctChapters(map) / BookMeta.totalBibleChapters;
  }

  int totalChaptersRead(int year) {
    final entries = progressService.allEntriesForYear(year);
    return _countDistinctChapters(_buildChaptersByBook(entries));
  }

  int currentStreak(int year, DateTime today) => _computeStreak(year, today);

  double monthlyCompletionRate(int year, int month, {DateTime? today}) {
    return _computeMonthlyRate(year, today ?? DateTime(year, month, 1),
        forcedMonth: month);
  }

  List<String> completedBooks(int year) {
    final entries = progressService.allEntriesForYear(year);
    return _resolveCompletedBooks(_buildChaptersByBook(entries));
  }

  // ──────────────────────────────────────────────────────────────────────
  // 내부 helpers.
  // ──────────────────────────────────────────────────────────────────────

  /// 연도 엔트리로부터 book → distinct chapters 맵 구성.
  /// 시편 119편 6분할은 chapter 119 하나로 병합 (Set 특성).
  Map<String, Set<int>> _buildChaptersByBook(List<ProgressEntry> entries) {
    final map = <String, Set<int>>{};
    for (final e in entries) {
      map.putIfAbsent(e.book, () => <int>{});
      for (int c = e.chapterStart; c <= e.chapterEnd; c++) {
        map[e.book]!.add(c);
      }
    }
    return map;
  }

  int _countDistinctChapters(Map<String, Set<int>> byBook) {
    return byBook.values.fold<int>(0, (s, v) => s + v.length);
  }

  /// 완독한 책 목록 (성경 순서).
  ///
  /// **시편 특이사항 (C-2)**: 시편은 3-cycle 구조라 1차 사이클만 완주해도
  /// distinct chapter 1~150 집합이 완성되어 "완독" 인정. 3회 모두 이수를
  /// 요구하려면 cycle 단위 체크 로직이 필요 (기획서 정책 미확정 — 현 동작
  /// 유지, 향후 재검토).
  List<String> _resolveCompletedBooks(Map<String, Set<int>> byBook) {
    final result = <String>[];
    for (final book in BookMeta.orderedBooks) {
      final total = BookMeta.chaptersOf(book);
      if (total == null) continue;
      final read = byBook[book];
      if (read == null) continue;
      if (read.length == total) result.add(book);
    }
    return result;
  }

  /// 스트릭 계산 (기획서-3 §3-3 느슨 정책, 연도 내 계산).
  ///
  /// **정책 (C-3)**: 오늘이 체크 완료면 오늘 포함, 미완이면 어제부터 역순.
  /// 연도 경계는 넘지 않음 — 연말-연초 연속 읽기 누적은 별도 정책 확정
  /// 시까지 보류. 1/1 오늘 + 미완이면 cursor 가 전년도 12/31 로 이동하여
  /// 즉시 루프 종료 → streak 0 반환 (안전).
  int _computeStreak(int year, DateTime today) {
    if (!scheduleService.isLoaded) return 0;
    int streak = 0;
    DateTime cursor = DateTime(today.year, today.month, today.day);

    if (!_isDayFullyChecked(year, cursor)) {
      cursor = cursor.subtract(const Duration(days: 1));
    }

    while (cursor.year == year) {
      if (!_isDayFullyChecked(year, cursor)) break;
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  /// 월간 완료율 — **오늘까지만 분모** 에 포함 (M-2).
  /// 현재 달에 대해서는 today.day 까지, 지난 달은 daysInMonth 전체,
  /// 미래 달은 0 반환.
  double _computeMonthlyRate(int year, DateTime today, {int? forcedMonth}) {
    if (!scheduleService.isLoaded) return 0;
    final month = forcedMonth ?? today.month;
    final daysInMonth = DateUtils.getDaysInMonth(year, month);

    int denominator;
    if (today.year == year && today.month == month) {
      denominator = today.day; // 이번 달 — 오늘까지만
    } else if (today.year > year ||
        (today.year == year && today.month > month)) {
      denominator = daysInMonth; // 지난 달
    } else {
      return 0; // 미래 달
    }
    if (denominator == 0) return 0;

    int completed = 0;
    for (int d = 1; d <= denominator; d++) {
      if (_isDayFullyChecked(year, DateTime(year, month, d))) completed++;
    }
    return completed / denominator;
  }

  /// 해당 day 의 모든 reading 이 체크되었는지.
  /// schedule == null (범위 밖 또는 로드 실패) 이면 false — 스트릭 중단 효과.
  bool _isDayFullyChecked(int year, DateTime date) {
    final dayNum = ScheduleService.dayOfYearFor(date);
    final schedule = scheduleService.forDay(dayNum);
    if (schedule == null) return false;
    final total = schedule.readings.length;
    if (total == 0) return false;
    final checked = progressService.checkedCountForDay(
      year,
      dayNum,
      schedule.readings,
    );
    return checked == total;
  }
}

/// 통계 화면 1회 빌드에 필요한 모든 값의 스냅샷.
/// StatsService.computeAll() 의 반환 타입.
class StatsSnapshot {
  const StatsSnapshot({
    required this.year,
    required this.totalChaptersRead,
    required this.yearlyProgressRate,
    required this.currentStreak,
    required this.monthlyCompletionRate,
    required this.completedBooks,
  });

  final int year;
  final int totalChaptersRead;
  final double yearlyProgressRate;
  final int currentStreak;
  final double monthlyCompletionRate;
  final List<String> completedBooks;
}
