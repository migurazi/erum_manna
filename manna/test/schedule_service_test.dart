// ScheduleService 단위 테스트.
//
// 실제 assets/schedule.json 을 테스트에서 직접 로드할 수 없으므로
// 파일을 File IO 로 읽어 loadFromJsonString 으로 주입하는 방식 사용.
// (Flutter test 환경에서 rootBundle 은 모킹이 번거로움)

import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:manna/models/reading.dart';
import 'package:manna/services/schedule_service.dart';

void main() {
  late ScheduleService svc;

  setUpAll(() {
    // 테스트 실행 디렉토리는 manna/ 이므로 상대 경로로 접근.
    final file = File('assets/schedule.json');
    expect(file.existsSync(), isTrue,
        reason: 'assets/schedule.json 파일이 있어야 함');
    svc = ScheduleService();
    svc.loadFromJsonString(file.readAsStringSync());
  });

  group('ScheduleService 기본', () {
    test('총 엔트리 수는 366 (365일 + 윤년 day 366)', () {
      expect(svc.totalDays, 366);
    });

    test('day 범위 밖은 null', () {
      expect(svc.forDay(0), isNull);
      expect(svc.forDay(367), isNull);
    });

    test('day 1 은 창세기 1장부터 시작', () {
      final d = svc.forDay(1)!;
      expect(d.day, 1);
      expect(d.dateMmdd, '01-01');
      final gen = d.readings.firstWhere((r) => r.book == '창세기');
      expect(gen.chapterStart, 1);
    });

    test('day 109 (4/19) 는 삼하 + 시 109편', () {
      final d = svc.forDay(109)!;
      expect(d.dateMmdd, '04-19');
      expect(d.readings.any((r) => r.book == '사무엘하'), isTrue);
      final psalm = d.readings.firstWhere((r) => r.book == '시편');
      expect(psalm.chapterStart, 109);
    });

    test('day 277 (10/4) 는 마태복음 시작 + 시 119편 분할', () {
      final d = svc.forDay(277)!;
      expect(d.dateMmdd, '10-04');
      expect(d.readings.any((r) => r.book == '마태복음'), isTrue);
      final psalm = d.readings.firstWhere((r) => r.book == '시편');
      expect(psalm.chapterStart, 119);
      expect(psalm.hasVerseRange, isTrue);
      expect(psalm.verseStart, 97);
      expect(psalm.verseEnd, 128);
    });

    test('day 359 (12/25) 는 3권 병합 + 시 49편', () {
      final d = svc.forDay(359)!;
      expect(d.dateMmdd, '12-25');
      final books = d.readings
          .where((r) => r.book != '시편')
          .map((r) => r.book)
          .toSet();
      expect(books, {'요한이서', '요한삼서', '유다서'});
      final psalm = d.readings.firstWhere((r) => r.book == '시편');
      expect(psalm.chapterStart, 49);
    });

    test('day 365 (12/31) 은 계 22장 완독', () {
      final d = svc.forDay(365)!;
      expect(d.dateMmdd, '12-31');
      final rev = d.readings.firstWhere((r) => r.book == '요한계시록');
      expect(rev.chapterEnd, 22);
    });

    test('day 366 은 윤년 감사 묵상일 (leap_only)', () {
      final d = svc.forDay(366)!;
      expect(d.leapOnly, isTrue);
      expect(d.title, '감사 묵상일');
      expect(d.readings.length, 1);
      expect(d.readings[0].book, '시편');
      expect(d.readings[0].chapterStart, 150);
    });
  });

  group('OT→NT 책 경계', () {
    // 주요 책 전환점을 크로스체크.
    void expectBookStart(int day, String book, int chapter) {
      final d = svc.forDay(day)!;
      final r = d.readings.firstWhere((r) => r.book == book);
      expect(r.chapterStart, chapter,
          reason: 'day $day 에 $book $chapter장 시작 기대');
    }

    test('창 1장 시작 = day 1', () => expectBookStart(1, '창세기', 1));
    test('출 1장 시작 = day 19', () => expectBookStart(19, '출애굽기', 1));
    test('민 1장 시작 = day 44', () => expectBookStart(44, '민수기', 1));
    test('삼상 1장 시작 = day 94', () => expectBookStart(94, '사무엘상', 1));
    test('삼하 1장 시작 = day 107', () => expectBookStart(107, '사무엘하', 1));
    test('마태복음 시작 = day 277', () => expectBookStart(277, '마태복음', 1));
    test('마가복음 시작 = day 288', () => expectBookStart(288, '마가복음', 1));
    test('누가복음 시작 = day 294', () => expectBookStart(294, '누가복음', 1));
    test('요한복음 시작 = day 306', () => expectBookStart(306, '요한복음', 1));
    test('사도행전 시작 = day 315', () => expectBookStart(315, '사도행전', 1));
    test('요한계시록 시작 = day 360', () => expectBookStart(360, '요한계시록', 1));
  });

  group('시편 사이클', () {
    test('day 1 = 시 1편', () {
      final psalm = svc.forDay(1)!.readings.firstWhere((r) => r.book == '시편');
      expect(psalm.chapterStart, 1);
    });

    test('day 119 = 시 119:1~32 (1차 사이클 분할 시작)', () {
      final psalm = svc.forDay(119)!.readings.firstWhere((r) => r.book == '시편');
      expect(psalm.chapterStart, 119);
      expect(psalm.verseStart, 1);
      expect(psalm.verseEnd, 32);
    });

    test('day 156 = 시 1편 (2차 사이클 시작)', () {
      final psalm = svc.forDay(156)!.readings.firstWhere((r) => r.book == '시편');
      expect(psalm.chapterStart, 1);
    });

    test('day 311 = 시 1편 (3차 사이클 시작)', () {
      final psalm = svc.forDay(311)!.readings.firstWhere((r) => r.book == '시편');
      expect(psalm.chapterStart, 1);
    });

    test('day 365 = 시 55편 (3차 사이클 미완 종료)', () {
      final psalm = svc.forDay(365)!.readings.firstWhere((r) => r.book == '시편');
      expect(psalm.chapterStart, 55);
    });
  });

  group('dayOfYearFor / isLeapYear', () {
    test('2025-01-01 = day 1', () {
      expect(ScheduleService.dayOfYearFor(DateTime(2025, 1, 1)), 1);
    });

    test('2025-12-31 = day 365', () {
      expect(ScheduleService.dayOfYearFor(DateTime(2025, 12, 31)), 365);
    });

    test('2024-12-31 (윤년) = day 366', () {
      expect(ScheduleService.dayOfYearFor(DateTime(2024, 12, 31)), 366);
    });

    test('윤년 판정', () {
      expect(ScheduleService.isLeapYear(2024), isTrue);
      expect(ScheduleService.isLeapYear(2025), isFalse);
      expect(ScheduleService.isLeapYear(2000), isTrue);  // 400 배수
      expect(ScheduleService.isLeapYear(1900), isFalse); // 100 배수지만 400 배수 아님
    });
  });

  group('Reading 표시 포맷', () {
    test('장 범위', () {
      const r = Reading(book: '창세기', chapterStart: 1, chapterEnd: 3);
      expect(r.toDisplay(), '창세기 1-3장');
    });

    test('단일 장', () {
      const r = Reading(book: '빌립보서', chapterStart: 4, chapterEnd: 4);
      expect(r.toDisplay(), '빌립보서 4장');
    });

    test('절 분할 (시 119)', () {
      const r = Reading(
        book: '시편', chapterStart: 119, chapterEnd: 119,
        verseStart: 1, verseEnd: 32,
      );
      expect(r.toDisplay(), '시편 119편 1-32절');
    });
  });
}
