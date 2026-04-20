// CalendarScreen 의 computeDayStatus 순수 함수 테스트.
// UI 에 의존하지 않는 로직만 분리 테스트.

import 'package:flutter_test/flutter_test.dart';
import 'package:manna/models/reading.dart';
import 'package:manna/models/schedule_day.dart';
import 'package:manna/screens/calendar_screen.dart';

void main() {
  const r1 = Reading(book: '사무엘하', chapterStart: 6, chapterEnd: 8);
  const r2 = Reading(book: '시편', chapterStart: 109, chapterEnd: 109);

  const schedule = ScheduleDay(
    day: 109,
    dateMmdd: '04-19',
    weekday: '토',
    readings: [r1, r2],
  );

  final today = DateTime(2026, 4, 19);

  group('computeDayStatus', () {
    test('schedule null → none', () {
      final s = computeDayStatus(
        date: today,
        schedule: null,
        checkedCount: 0,
        today: today,
      );
      expect(s, DayStatus.none);
    });

    test('모두 체크 → complete', () {
      final s = computeDayStatus(
        date: today,
        schedule: schedule,
        checkedCount: 2,
        today: today,
      );
      expect(s, DayStatus.complete);
    });

    test('일부 체크 → partial', () {
      final s = computeDayStatus(
        date: today,
        schedule: schedule,
        checkedCount: 1,
        today: today,
      );
      expect(s, DayStatus.partial);
    });

    test('오늘·과거 + 미체크 → none', () {
      final s = computeDayStatus(
        date: today,
        schedule: schedule,
        checkedCount: 0,
        today: today,
      );
      expect(s, DayStatus.none);
    });

    test('미래 + 미체크 → future', () {
      final s = computeDayStatus(
        date: DateTime(2026, 4, 30),
        schedule: schedule,
        checkedCount: 0,
        today: today,
      );
      expect(s, DayStatus.future);
    });

    test('미래 + 일부 체크 → partial (미리 읽음 인정)', () {
      final s = computeDayStatus(
        date: DateTime(2026, 4, 30),
        schedule: schedule,
        checkedCount: 1,
        today: today,
      );
      expect(s, DayStatus.partial);
    });

    test('미래 + 모두 체크 → complete', () {
      final s = computeDayStatus(
        date: DateTime(2026, 4, 30),
        schedule: schedule,
        checkedCount: 2,
        today: today,
      );
      expect(s, DayStatus.complete);
    });

    test('오늘(같은 일자) 은 미래로 취급 안 함 — 체크 0 이면 none', () {
      final s = computeDayStatus(
        date: today,
        schedule: schedule,
        checkedCount: 0,
        today: today,
      );
      expect(s, DayStatus.none);
    });

    test('readings 비어 있으면 complete 아님 (total==0 방어)', () {
      const empty = ScheduleDay(
        day: 1,
        dateMmdd: '01-01',
        weekday: '수',
        readings: [],
      );
      final s = computeDayStatus(
        date: today,
        schedule: empty,
        checkedCount: 0,
        today: today,
      );
      expect(s, DayStatus.none);
    });
  });

  group('월 경계 DateTime 계산 (L-3)', () {
    test('1월에서 month-1 은 전년 12월로 overflow', () {
      final jan = DateTime(2026, 1, 1);
      final prev = DateTime(jan.year, jan.month - 1, 1);
      expect(prev.year, 2025);
      expect(prev.month, 12);
    });

    test('12월에서 month+1 은 차년 1월로 overflow', () {
      final dec = DateTime(2026, 12, 1);
      final next = DateTime(dec.year, dec.month + 1, 1);
      expect(next.year, 2027);
      expect(next.month, 1);
    });
  });
}
