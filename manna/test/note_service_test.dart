// NoteService 단위 테스트.

import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:manna/models/note.dart';
import 'package:manna/models/reading.dart';
import 'package:manna/services/note_service.dart';

void main() {
  late Directory tempDir;

  setUpAll(() {
    tempDir = Directory.systemTemp.createTempSync('manna_notes_test_');
    Hive.init(tempDir.path);
  });

  tearDownAll(() async {
    await Hive.close();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  int serviceSeq = 0;
  Future<NoteService> newService() async {
    serviceSeq++;
    final uniq = '${DateTime.now().microsecondsSinceEpoch}_$serviceSeq';
    final svc = NoteService(boxName: 'notes_test_$uniq');
    await svc.load();
    return svc;
  }

  const samHa = Reading(book: '사무엘하', chapterStart: 6, chapterEnd: 8);
  const psalm109 = Reading(book: '시편', chapterStart: 109, chapterEnd: 109);

  group('Note 모델', () {
    test('빠른 루프로 생성해도 id 유일성 보장 (L-3 시퀀스 카운터)', () {
      final ids = <String>{};
      for (int i = 0; i < 1000; i++) {
        final n = Note.create(
          year: 2026, day: 1, readingIndex: 0,
          reading: samHa, body: 'x$i',
        );
        ids.add(n.id);
      }
      expect(ids.length, 1000);
    });

    test('Note.create 는 timestamp 기반 id 와 동일 created/updated', () {
      final n = Note.create(
        year: 2026,
        day: 109,
        readingIndex: 0,
        reading: samHa,
        body: '오늘의 만나',
      );
      expect(n.id, isNotEmpty);
      expect(n.createdAt, n.updatedAt);
    });

    test('copyWithBody 는 updatedAt 갱신, createdAt 보존', () async {
      final n = Note.create(
        year: 2026,
        day: 109,
        readingIndex: 0,
        reading: samHa,
        body: '원본',
      );
      // microsecond 간격 보장.
      await Future<void>.delayed(const Duration(milliseconds: 2));
      final n2 = n.copyWithBody('수정본');
      expect(n2.body, '수정본');
      expect(n2.createdAt, n.createdAt);
      expect(n2.updatedAt.isAfter(n.updatedAt), isTrue);
      expect(n2.id, n.id);
    });

    test('referenceDisplay — 절 분할', () {
      const r = Reading(
        book: '시편', chapterStart: 119, chapterEnd: 119,
        verseStart: 1, verseEnd: 32,
      );
      final n = Note.create(
        year: 2026, day: 119, readingIndex: 1,
        reading: r, body: 'X',
      );
      expect(n.referenceDisplay(), '시편 119편 1-32절');
    });
  });

  group('NoteService CRUD', () {
    test('open 전 호출 → StateError', () {
      final svc = NoteService(boxName: 'unopened');
      expect(() => svc.listByYear(2026), throwsStateError);
    });

    test('초기 상태는 비어있음', () async {
      final svc = await newService();
      expect(svc.count, 0);
      expect(svc.listByYear(2026), isEmpty);
    });

    test('create 시 body 공백만 → null + 저장 안 됨', () async {
      final svc = await newService();
      final r = await svc.create(
        year: 2026, day: 109, readingIndex: 0,
        reading: samHa, body: '   ',
      );
      expect(r, isNull);
      expect(svc.count, 0);
    });

    test('create 정상 → count 1 + byId 조회 가능', () async {
      final svc = await newService();
      final n = await svc.create(
        year: 2026, day: 109, readingIndex: 0,
        reading: samHa, body: '오늘의 만나',
      );
      expect(n, isNotNull);
      expect(svc.count, 1);
      expect(svc.byId(n!.id)?.body, '오늘의 만나');
    });

    test('update 정상 → body 교체 + updatedAt 갱신', () async {
      final svc = await newService();
      final n = await svc.create(
        year: 2026, day: 109, readingIndex: 0,
        reading: samHa, body: '원본',
      );
      await Future<void>.delayed(const Duration(milliseconds: 2));
      final updated = await svc.update(n!.id, '수정본');
      expect(updated?.body, '수정본');
      expect(updated!.updatedAt.isAfter(n.createdAt), isTrue);
    });

    test('update body 공백 → null 반환, 저장 변경 없음 (C-2 정책)', () async {
      final svc = await newService();
      final n = await svc.create(
        year: 2026, day: 109, readingIndex: 0,
        reading: samHa, body: '원본',
      );
      final result = await svc.update(n!.id, '  ');
      expect(result, isNull);
      // 원본 유지, 암묵 삭제 안 함.
      expect(svc.count, 1);
      expect(svc.byId(n.id)?.body, '원본');
    });

    test('update 존재하지 않는 id → null', () async {
      final svc = await newService();
      final result = await svc.update('nonexistent', 'X');
      expect(result, isNull);
    });

    test('delete 정상', () async {
      final svc = await newService();
      final n = await svc.create(
        year: 2026, day: 109, readingIndex: 0,
        reading: samHa, body: 'X',
      );
      await svc.delete(n!.id);
      expect(svc.count, 0);
      expect(svc.byId(n.id), isNull);
    });
  });

  group('쿼리', () {
    test('listByReading 은 해당 index 만 반환 (createdAt 오름차순)', () async {
      final svc = await newService();
      final first = await svc.create(
        year: 2026, day: 109, readingIndex: 0,
        reading: samHa, body: '첫번째',
      );
      await Future<void>.delayed(const Duration(milliseconds: 2));
      final second = await svc.create(
        year: 2026, day: 109, readingIndex: 0,
        reading: samHa, body: '두번째',
      );
      await svc.create(
        year: 2026, day: 109, readingIndex: 1,
        reading: psalm109, body: '시편용',
      );
      final list = svc.listByReading(2026, 109, 0);
      expect(list.length, 2);
      expect(list[0].id, first!.id);
      expect(list[1].id, second!.id);
    });

    test('listByYear 는 최신순 (내림차순)', () async {
      final svc = await newService();
      final n1 = await svc.create(
        year: 2026, day: 100, readingIndex: 0,
        reading: samHa, body: '이른것',
      );
      await Future<void>.delayed(const Duration(milliseconds: 2));
      final n2 = await svc.create(
        year: 2026, day: 109, readingIndex: 0,
        reading: samHa, body: '나중것',
      );
      final list = svc.listByYear(2026);
      expect(list[0].id, n2!.id);
      expect(list[1].id, n1!.id);
    });

    test('listByDay 는 같은 (year, day) 의 모든 reading 병합', () async {
      final svc = await newService();
      await svc.create(
        year: 2026, day: 109, readingIndex: 0,
        reading: samHa, body: 'A',
      );
      await svc.create(
        year: 2026, day: 109, readingIndex: 1,
        reading: psalm109, body: 'B',
      );
      await svc.create(
        year: 2026, day: 110, readingIndex: 0,
        reading: samHa, body: 'C',
      );
      final list = svc.listByDay(2026, 109);
      expect(list.length, 2);
      expect(list.map((n) => n.body).toSet(), {'A', 'B'});
    });

    test('연도 간 격리 — 2025 메모가 2026 쿼리에 포함 안 됨', () async {
      final svc = await newService();
      await svc.create(
        year: 2025, day: 109, readingIndex: 0,
        reading: samHa, body: '이전연도',
      );
      await svc.create(
        year: 2026, day: 109, readingIndex: 0,
        reading: samHa, body: '올해',
      );
      expect(svc.listByYear(2026).length, 1);
      expect(svc.listByYear(2025).length, 1);
      expect(svc.listByReading(2026, 109, 0).first.body, '올해');
    });

    test('clearYear 는 해당 연도만 삭제', () async {
      final svc = await newService();
      await svc.create(
        year: 2025, day: 100, readingIndex: 0,
        reading: samHa, body: '보존',
      );
      await svc.create(
        year: 2026, day: 109, readingIndex: 0,
        reading: samHa, body: '삭제됨',
      );
      await svc.clearYear(2026);
      expect(svc.listByYear(2025).length, 1);
      expect(svc.listByYear(2026), isEmpty);
    });
  });
}
