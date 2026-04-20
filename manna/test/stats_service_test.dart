// StatsService 단위 테스트.
//
// - Hive 는 tempDir 초기화
// - ScheduleService 는 실제 assets/schedule.json 로드
// - 각 테스트는 고유 box 사용으로 격리

import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:manna/models/book_meta.dart';
import 'package:manna/models/reading.dart';
import 'package:manna/services/progress_service.dart';
import 'package:manna/services/schedule_service.dart';
import 'package:manna/services/stats_service.dart';

void main() {
  late Directory tempDir;
  late ScheduleService schedule;

  setUpAll(() {
    tempDir = Directory.systemTemp.createTempSync('manna_stats_test_');
    Hive.init(tempDir.path);

    final file = File('assets/schedule.json');
    expect(file.existsSync(), isTrue);
    schedule = ScheduleService();
    schedule.loadFromJsonString(file.readAsStringSync());
  });

  tearDownAll(() async {
    await Hive.close();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  int boxSeq = 0;
  Future<(ProgressService, StatsService)> newStats() async {
    // microsecondsSinceEpoch 는 빠른 연속 호출 시 충돌 가능 → counter 결합.
    boxSeq++;
    final uniq = '${DateTime.now().microsecondsSinceEpoch}_$boxSeq';
    final progress = ProgressService(boxName: 'stats_$uniq');
    await progress.load();
    final stats = StatsService(
      scheduleService: schedule,
      progressService: progress,
    );
    return (progress, stats);
  }

  /// 특정 day 의 모든 reading 을 체크 — "완전 체크된 날" 만드는 헬퍼.
  Future<void> checkFullDay(ProgressService progress, int year, int day) async {
    final s = schedule.forDay(day)!;
    for (final r in s.readings) {
      await progress.check(year, day, r);
    }
  }

  group('BookMeta 불변식', () {
    test('총 장 수는 1189', () {
      expect(BookMeta.totalBibleChapters, 1189);
    });

    test('OT 39권 + NT 27권 = 66권', () {
      expect(BookMeta.chapters.length, 66);
    });

    test('chaptersOf(사무엘하) = 24', () {
      expect(BookMeta.chaptersOf('사무엘하'), 24);
    });

    test('chaptersOf(없는책) = null', () {
      expect(BookMeta.chaptersOf('없는책'), isNull);
    });
  });

  group('yearlyProgressRate / totalChaptersRead', () {
    test('체크 없음 → 0', () async {
      final (_, stats) = await newStats();
      expect(stats.yearlyProgressRate(2026), 0);
      expect(stats.totalChaptersRead(2026), 0);
    });

    test('1일치 체크 → 해당 장 수 (중복 제거)', () async {
      final (progress, stats) = await newStats();
      // day 1 = 창 1~3 + 시 1
      await checkFullDay(progress, 2026, 1);
      // distinct chapters: 창 1, 창 2, 창 3, 시 1 = 4장
      expect(stats.totalChaptersRead(2026), 4);
    });

    test('시편 119편 절 분할 6건은 chapter 119 로 1번만 카운트 (중복 제거)', () async {
      final (progress, stats) = await newStats();
      // schedule 의 시편 119편 관련 reading 을 전부 체크
      // 1차 사이클: day 119~124 각각 시 119:X~Y 절 분할
      for (int d = 119; d <= 124; d++) {
        final s = schedule.forDay(d)!;
        final psalm = s.readings.firstWhere((r) => r.book == '시편');
        await progress.check(2026, d, psalm);
      }
      // distinct (book, chapter) pair: '시편_119' 하나만 추가되어야 함
      final distinct = stats.totalChaptersRead(2026);
      expect(distinct, 1);
    });
  });

  group('currentStreak (느슨 정책)', () {
    final today = DateTime(2026, 4, 19); // day 109

    test('아무것도 체크 안 함 → 0', () async {
      final (_, stats) = await newStats();
      expect(stats.currentStreak(2026, today), 0);
    });

    test('오늘만 전부 체크 → 1', () async {
      final (progress, stats) = await newStats();
      await checkFullDay(progress, 2026, 109);
      expect(stats.currentStreak(2026, today), 1);
    });

    test('오늘 미완 + 어제 완료 → 1 (어제부터 역순 시작)', () async {
      final (progress, stats) = await newStats();
      await checkFullDay(progress, 2026, 108);
      expect(stats.currentStreak(2026, today), 1);
    });

    test('오늘 + 어제 + 그제 완료 → 3', () async {
      final (progress, stats) = await newStats();
      await checkFullDay(progress, 2026, 107);
      await checkFullDay(progress, 2026, 108);
      await checkFullDay(progress, 2026, 109);
      expect(stats.currentStreak(2026, today), 3);
    });

    test('중간이 빠짐 → 빠진 지점에서 중단', () async {
      final (progress, stats) = await newStats();
      await checkFullDay(progress, 2026, 109); // 오늘
      // 108 skip
      await checkFullDay(progress, 2026, 107); // 그제
      expect(stats.currentStreak(2026, today), 1);
    });

    test('연도 경계에서 중단 (단일 연도 내 계산)', () async {
      final (progress, stats) = await newStats();
      final jan2 = DateTime(2026, 1, 2); // day 2
      await checkFullDay(progress, 2026, 1);
      await checkFullDay(progress, 2026, 2);
      expect(stats.currentStreak(2026, jan2), 2);
      // 1/1 이전으로는 안 넘어감
    });

    test('1/1 오늘 + 미완 → 0 (C-3 경계)', () async {
      final (_, stats) = await newStats();
      final jan1 = DateTime(2026, 1, 1);
      expect(stats.currentStreak(2026, jan1), 0);
    });

    test('1/1 오늘 + 완료 → 1 (연도 시작 스트릭)', () async {
      final (progress, stats) = await newStats();
      await checkFullDay(progress, 2026, 1);
      expect(stats.currentStreak(2026, DateTime(2026, 1, 1)), 1);
    });
  });

  group('monthlyCompletionRate', () {
    test('빈 상태 → 0', () async {
      final (_, stats) = await newStats();
      // 지난 달 (3월) 조회 — 분모는 31일
      final rate = stats.monthlyCompletionRate(2026, 3,
          today: DateTime(2026, 4, 1));
      expect(rate, 0);
    });

    test('이번 달 = 분모는 오늘까지만 (M-2)', () async {
      final (progress, stats) = await newStats();
      // 4/1 체크. 오늘이 4/5 이면 분모 = 5 (not 30).
      await checkFullDay(progress, 2026, 91); // 4/1 = day 91
      final rate = stats.monthlyCompletionRate(2026, 4,
          today: DateTime(2026, 4, 5));
      expect(rate, closeTo(1 / 5, 0.0001));
    });

    test('지난 달 = 전체 일수 분모', () async {
      final (progress, stats) = await newStats();
      // 3월 15일 = day 74
      await checkFullDay(progress, 2026, 74);
      final rate = stats.monthlyCompletionRate(2026, 3,
          today: DateTime(2026, 4, 10));
      // 3월은 31일이므로 1/31
      expect(rate, closeTo(1 / 31, 0.0001));
    });

    test('미래 달 → 0', () async {
      final (_, stats) = await newStats();
      final rate = stats.monthlyCompletionRate(2026, 6,
          today: DateTime(2026, 4, 10));
      expect(rate, 0);
    });
  });

  group('computeAll 단일 진입점 (C-1)', () {
    test('snapshot 이 개별 접근자와 동일한 값', () async {
      final (progress, stats) = await newStats();
      await checkFullDay(progress, 2026, 91); // 4/1
      await checkFullDay(progress, 2026, 92); // 4/2 룻기 시작 이전일 수 있음

      final today = DateTime(2026, 4, 5);
      final snap = stats.computeAll(2026, today);

      expect(snap.totalChaptersRead, stats.totalChaptersRead(2026));
      expect(snap.yearlyProgressRate, stats.yearlyProgressRate(2026));
      expect(snap.currentStreak, stats.currentStreak(2026, today));
      expect(
        snap.monthlyCompletionRate,
        closeTo(stats.monthlyCompletionRate(2026, 4, today: today), 0.0001),
      );
    });
  });

  group('completedBooks', () {
    test('아무것도 체크 안 함 → 빈 목록', () async {
      final (_, stats) = await newStats();
      expect(stats.completedBooks(2026), isEmpty);
    });

    test('룻기 4장 모두 체크 → 룻기 완독', () async {
      final (progress, stats) = await newStats();
      // 룻기는 4/2(day 92) 룻 1~2, 4/3(day 93) 룻 3~4 (대략, 실제 값은 schedule 의존)
      // 정확한 일자는 schedule.json 에 의존하므로 직접 reading 생성 방식으로 체크
      const r12 = Reading(book: '룻기', chapterStart: 1, chapterEnd: 2);
      const r34 = Reading(book: '룻기', chapterStart: 3, chapterEnd: 4);
      await progress.check(2026, 92, r12);
      await progress.check(2026, 93, r34);

      final completed = stats.completedBooks(2026);
      expect(completed, contains('룻기'));
    });

    test('룻기 1~3장만 체크 → 미완독', () async {
      final (progress, stats) = await newStats();
      const r13 = Reading(book: '룻기', chapterStart: 1, chapterEnd: 3);
      await progress.check(2026, 92, r13);
      expect(stats.completedBooks(2026), isNot(contains('룻기')));
    });

    test('완독 목록은 성경 순서 (창세기 가장 먼저)', () async {
      final (progress, stats) = await newStats();
      // 유다서(1장) + 룻기(4장) 완독 후 순서 검증
      const jude = Reading(book: '유다서', chapterStart: 1, chapterEnd: 1);
      const r12 = Reading(book: '룻기', chapterStart: 1, chapterEnd: 2);
      const r34 = Reading(book: '룻기', chapterStart: 3, chapterEnd: 4);
      await progress.check(2026, 359, jude);
      await progress.check(2026, 92, r12);
      await progress.check(2026, 93, r34);

      final completed = stats.completedBooks(2026);
      // 룻기가 유다서보다 먼저 나와야 함 (성경 순서)
      expect(completed.indexOf('룻기'), lessThan(completed.indexOf('유다서')));
    });
  });
}
