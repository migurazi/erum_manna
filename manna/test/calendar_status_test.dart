// CalendarScreen computeDayStatus 순수 함수 테스트.
// 체크 단위는 장(chapter unit) 기준 — verse 분할은 1 unit.

import 'package:flutter_test/flutter_test.dart';
import 'package:manna/models/reading.dart';
import 'package:manna/models/schedule_day.dart';
import 'package:manna/screens/calendar_screen.dart';

void main() {
  // 삼하 6-8 (3장) + 시 109 (1장) = 총 4 unit
  const r1 = Reading(book: '사무엘하', chapterStart: 6, chapterEnd: 8);
  const r2 = Reading(book: '시편', chapterStart: 109, chapterEnd: 109);
  const schedule = ScheduleDay(
    day: 109,
    dateMmdd: '04-19',
    weekday: '토',
    readings: [r1, r2],
  );
  const totalUnits = 4;

  final today = DateTime(2026, 4, 19);

  DayStatus compute({
    DateTime? date,
    ScheduleDay? sched = schedule,
    int total = totalUnits,
    int checked = 0,
  }) {
    return computeDayStatus(
      date: date ?? today,
      schedule: sched,
      totalUnits: total,
      checkedUnits: checked,
      today: today,
    );
  }

  group('computeDayStatus — 장 단위', () {
    test('schedule null → none', () {
      expect(compute(sched: null), DayStatus.none);
    });

    test('totalUnits 0 → none', () {
      expect(compute(total: 0, checked: 0), DayStatus.none);
    });

    test('모두 체크 (4/4) → complete', () {
      expect(compute(checked: 4), DayStatus.complete);
    });

    test('일부 체크 (2/4) → partial', () {
      expect(compute(checked: 2), DayStatus.partial);
    });

    test('오늘·과거 + 미체크 → none', () {
      expect(compute(checked: 0), DayStatus.none);
    });

    test('미래 + 미체크 → none (시각 소음 회피)', () {
      expect(compute(date: DateTime(2026, 4, 30), checked: 0),
          DayStatus.none);
    });

    test('미래 + 일부 체크 → future (미리 읽음)', () {
      expect(compute(date: DateTime(2026, 4, 30), checked: 2),
          DayStatus.future);
    });

    test('미래 + 모두 체크 → future (미리 읽음 강조)', () {
      expect(compute(date: DateTime(2026, 4, 30), checked: 4),
          DayStatus.future);
    });
  });

  group('월 경계 DateTime 계산', () {
    test('1월에서 month-1 은 전년 12월', () {
      final prev = DateTime(2026, 0, 1);
      expect(prev.year, 2025);
      expect(prev.month, 12);
    });

    test('12월에서 month+1 은 차년 1월', () {
      final next = DateTime(2026, 13, 1);
      expect(next.year, 2027);
      expect(next.month, 1);
    });
  });
}
