// ProgressService 단위 테스트.
//
// Hive 는 Flutter test 환경에서 Hive.init(tempDir) 로 초기화.
// 각 테스트는 unique boxName 을 써서 격리.

import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:manna/models/progress_entry.dart';
import 'package:manna/models/reading.dart';
import 'package:manna/services/progress_service.dart';

void main() {
  late Directory tempDir;

  setUpAll(() {
    tempDir = Directory.systemTemp.createTempSync('manna_hive_test_');
    Hive.init(tempDir.path);
  });

  tearDownAll(() async {
    await Hive.close();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {
      // Windows 일부 환경에서 테스트 종료 직후 파일 잠김 가능 — 무시.
    }
  });

  /// 각 호출마다 고유 boxName — timestamp + counter 결합 (race 방지).
  int openSeq = 0;
  Future<ProgressService> openNewService() async {
    openSeq++;
    final uniq = '${DateTime.now().microsecondsSinceEpoch}_$openSeq';
    final svc = ProgressService(boxName: 'progress_test_$uniq');
    await svc.load();
    return svc;
  }

  const samHa = Reading(book: '사무엘하', chapterStart: 6, chapterEnd: 8);
  const psalm109 = Reading(book: '시편', chapterStart: 109, chapterEnd: 109);
  const psalm119split = Reading(
    book: '시편',
    chapterStart: 119,
    chapterEnd: 119,
    verseStart: 1,
    verseEnd: 32,
  );

  group('ProgressEntry.buildKey', () {
    test('일반 장 범위', () {
      final key = ProgressEntry.buildKey(
        year: 2026,
        day: 109,
        book: '사무엘하',
        chapterStart: 6,
        chapterEnd: 8,
      );
      expect(key, '2026_109_사무엘하_6_8_0');
    });

    test('절 분할 (시 119)', () {
      final key = ProgressEntry.buildKey(
        year: 2026,
        day: 119,
        book: '시편',
        chapterStart: 119,
        chapterEnd: 119,
        verseStart: 1,
      );
      expect(key, '2026_119_시편_119_119_1');
    });

    test('keyForReading 은 buildKey 와 동일', () {
      final k1 = ProgressEntry.buildKey(
        year: 2026, day: 109,
        book: samHa.book, chapterStart: samHa.chapterStart, chapterEnd: samHa.chapterEnd,
      );
      final k2 = ProgressEntry.keyForReading(year: 2026, day: 109, reading: samHa);
      expect(k1, k2);
    });
  });

  group('ProgressService 기본 CRUD', () {
    test('open 전 호출 시 StateError', () {
      final svc = ProgressService(boxName: 'unopened');
      expect(() => svc.isChecked(2026, 109, samHa), throwsStateError);
    });

    test('초기 상태는 미체크', () async {
      final svc = await openNewService();
      expect(svc.isChecked(2026, 109, samHa), isFalse);
      expect(svc.entryCount, 0);
    });

    test('check 후 isChecked = true', () async {
      final svc = await openNewService();
      await svc.check(2026, 109, samHa);
      expect(svc.isChecked(2026, 109, samHa), isTrue);
      expect(svc.entryCount, 1);
    });

    test('같은 reading 을 중복 check 해도 엔트리 1개 (UPSERT)', () async {
      final svc = await openNewService();
      await svc.check(2026, 109, samHa);
      await svc.check(2026, 109, samHa);
      expect(svc.entryCount, 1);
    });

    test('uncheck 후 isChecked = false', () async {
      final svc = await openNewService();
      await svc.check(2026, 109, samHa);
      await svc.uncheck(2026, 109, samHa);
      expect(svc.isChecked(2026, 109, samHa), isFalse);
      expect(svc.entryCount, 0);
    });

    test('미체크 상태에서 uncheck 해도 예외 없음', () async {
      final svc = await openNewService();
      await svc.uncheck(2026, 109, samHa);
      expect(svc.entryCount, 0);
    });
  });

  group('다중 reading · 연도 격리', () {
    test('같은 day 내 여러 reading 각각 체크', () async {
      final svc = await openNewService();
      await svc.check(2026, 109, samHa);
      await svc.check(2026, 109, psalm109);
      expect(svc.isChecked(2026, 109, samHa), isTrue);
      expect(svc.isChecked(2026, 109, psalm109), isTrue);
      expect(svc.entryCount, 2);
    });

    test('절 분할 reading 은 장 전체 reading 과 다른 키', () async {
      final svc = await openNewService();
      const psalm119full = Reading(book: '시편', chapterStart: 119, chapterEnd: 119);
      await svc.check(2026, 119, psalm119split);
      expect(svc.isChecked(2026, 119, psalm119split), isTrue);
      expect(svc.isChecked(2026, 119, psalm119full), isFalse); // verseStart 가 0 vs 1
    });

    test('연도 간 분리 — 2026 체크가 2025 에 영향 없음', () async {
      final svc = await openNewService();
      await svc.check(2026, 109, samHa);
      expect(svc.isChecked(2025, 109, samHa), isFalse);
      expect(svc.isChecked(2026, 109, samHa), isTrue);
    });

    test('entriesForDay 는 해당 day 의 엔트리만 반환', () async {
      final svc = await openNewService();
      await svc.check(2026, 109, samHa);
      await svc.check(2026, 109, psalm109);
      await svc.check(2026, 110, samHa); // 다른 day
      final entries = svc.entriesForDay(2026, 109);
      expect(entries.length, 2);
      expect(entries.every((e) => e.year == 2026 && e.day == 109), isTrue);
    });

    test('checkedCountForDay', () async {
      final svc = await openNewService();
      await svc.check(2026, 109, samHa);
      final count = svc.checkedCountForDay(2026, 109, [samHa, psalm109]);
      expect(count, 1);
    });

    test('clearYear 는 해당 연도만 삭제', () async {
      final svc = await openNewService();
      await svc.check(2025, 100, samHa);
      await svc.check(2026, 109, samHa);
      await svc.check(2026, 110, psalm109);
      await svc.clearYear(2026);
      expect(svc.isChecked(2025, 100, samHa), isTrue);
      expect(svc.isChecked(2026, 109, samHa), isFalse);
      expect(svc.isChecked(2026, 110, psalm109), isFalse);
      expect(svc.entryCount, 1);
    });

    test('clearYear prefix overlap 안전 — year=202 가 2026·2025 건드리지 않음 (M-2)', () async {
      final svc = await openNewService();
      await svc.check(2025, 100, samHa);
      await svc.check(2026, 109, samHa);
      await svc.clearYear(202); // 의도치 않은 year 값
      // 2025, 2026 은 그대로 있어야 함 (startsWith 취약성 회피 검증).
      expect(svc.isChecked(2025, 100, samHa), isTrue);
      expect(svc.isChecked(2026, 109, samHa), isTrue);
      expect(svc.entryCount, 2);
    });
  });

  group('ProgressEntry 직렬화', () {
    test('toMap → fromMap 왕복', () async {
      final svc = await openNewService();
      await svc.check(2026, 119, psalm119split);
      final entries = svc.entriesForDay(2026, 119);
      expect(entries.length, 1);
      final e = entries.first;
      expect(e.book, '시편');
      expect(e.chapterStart, 119);
      expect(e.chapterEnd, 119);
      expect(e.verseStart, 1);
      expect(e.verseEnd, 32);
    });
  });

}
