// BibleTextService 단위 테스트.
// 실 에셋 파일을 File IO 로 읽어 loadFromBooks 우회 주입.

import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:manna/services/bible_text_service.dart';

void main() {
  late BibleTextService svc;

  setUpAll(() {
    final file = File('assets/bible/krv_1938.json');
    expect(file.existsSync(), isTrue,
        reason: 'assets/bible/krv_1938.json 파일이 있어야 함');
    final raw = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    svc = BibleTextService();
    svc.loadFromBooks((raw['books'] as Map).cast<String, dynamic>());
  });

  group('북 매핑 지원', () {
    test('66권 모두 supports()==true', () {
      const books = [
        '창세기', '출애굽기', '레위기', '민수기', '신명기',
        '여호수아', '사사기', '룻기', '사무엘상', '사무엘하',
        '열왕기상', '열왕기하', '역대상', '역대하', '에스라',
        '느헤미야', '에스더', '욥기', '시편', '잠언',
        '전도서', '아가', '이사야', '예레미야', '예레미야애가',
        '에스겔', '다니엘', '호세아', '요엘', '아모스',
        '오바댜', '요나', '미가', '나훔', '하박국',
        '스바냐', '학개', '스가랴', '말라기',
        '마태복음', '마가복음', '누가복음', '요한복음',
        '사도행전', '로마서', '고린도전서', '고린도후서',
        '갈라디아서', '에베소서', '빌립보서', '골로새서',
        '데살로니가전서', '데살로니가후서',
        '디모데전서', '디모데후서', '디도서', '빌레몬서',
        '히브리서', '야고보서',
        '베드로전서', '베드로후서',
        '요한일서', '요한이서', '요한삼서', '유다서',
        '요한계시록',
      ];
      for (final b in books) {
        expect(svc.supports(b), isTrue, reason: b);
      }
    });

    test('알 수 없는 책 → 빈 결과', () {
      expect(svc.supports('없는책'), isFalse);
      expect(svc.versesOf('없는책', 1), isEmpty);
    });
  });

  group('versesOf', () {
    test('창세기 1장 첫 절', () {
      final verses = svc.versesOf('창세기', 1);
      expect(verses.isNotEmpty, isTrue);
      expect(verses[1], contains('태초에'));
    });

    test('요한계시록 22장 마지막 절 존재', () {
      final verses = svc.versesOf('요한계시록', 22);
      expect(verses.isNotEmpty, isTrue);
      expect(verses.keys.reduce((a, b) => a > b ? a : b), greaterThanOrEqualTo(20));
    });

    test('존재하지 않는 장 → 빈 맵', () {
      final verses = svc.versesOf('창세기', 999);
      expect(verses, isEmpty);
    });
  });

  group('chapterRange', () {
    test('창세기 1-3장 → 3개 BibleChapter', () {
      final chapters = svc.chapterRange('창세기', 1, 3);
      expect(chapters.length, 3);
      expect(chapters[0].chapter, 1);
      expect(chapters[2].chapter, 3);
      expect(chapters[0].verses.first.verse, 1);
    });

    test('chapterEnd < chapterStart → 빈 리스트', () {
      final chapters = svc.chapterRange('창세기', 3, 1);
      expect(chapters, isEmpty);
    });

    test('빌립보서 (4장) 전체 - 장 번호 순서', () {
      final chapters = svc.chapterRange('빌립보서', 1, 4);
      expect(chapters.length, 4);
      for (int i = 0; i < 4; i++) {
        expect(chapters[i].chapter, i + 1);
      }
    });
  });

  group('verseRange (시 119 분할, List 반환 M-2)', () {
    test('시편 119:1~32 → 1개 chapter, 32 절', () {
      final list = svc.verseRange('시편', 119, 1, 32);
      expect(list.length, 1);
      expect(list[0].verses.length, 32);
      expect(list[0].verses.first.verse, 1);
      expect(list[0].verses.last.verse, 32);
    });

    test('시편 119:153~176 → 24절', () {
      final list = svc.verseRange('시편', 119, 153, 176);
      expect(list.length, 1);
      expect(list[0].verses.length, 24);
    });

    test('범위 밖 절은 누락 (partial coverage)', () {
      final list = svc.verseRange('창세기', 1, 1, 999);
      expect(list.length, 1);
      expect(list[0].verses.length, greaterThan(10));
    });

    test('존재하지 않는 장 → 빈 리스트', () {
      final list = svc.verseRange('창세기', 999, 1, 5);
      expect(list, isEmpty);
    });
  });

  group('HTML 엔티티 디코딩', () {
    test('&#x27; 는 아포스트로피로 변환됨', () {
      // 창세기 3:1 에 뱀의 따옴표 인용이 포함되어 있어 &#x27; 원본 포함.
      final verses = svc.versesOf('창세기', 3);
      final verse1 = verses[1]!;
      expect(verse1.contains('&#x27;'), isFalse,
          reason: '엔티티가 그대로 남아있으면 안 됨');
      expect(verse1.contains('&#'), isFalse, reason: '모든 엔티티 디코딩');
    });

    test('인용 문구가 작은따옴표로 보임', () {
      // 창 3:1 은 전형적으로 인용("하나님이 참으로...") 포함.
      final v = svc.versesOf('창세기', 3)[1]!;
      expect(v.contains("'"), isTrue, reason: '아포스트로피 존재');
    });
  });

  group('66권 무결성 (L-4)', () {
    test('모든 책 첫 장 1절 존재', () {
      const books = [
        '창세기', '출애굽기', '레위기', '민수기', '신명기',
        '여호수아', '사사기', '룻기', '사무엘상', '사무엘하',
        '열왕기상', '열왕기하', '역대상', '역대하', '에스라',
        '느헤미야', '에스더', '욥기', '시편', '잠언',
        '전도서', '아가', '이사야', '예레미야', '예레미야애가',
        '에스겔', '다니엘', '호세아', '요엘', '아모스',
        '오바댜', '요나', '미가', '나훔', '하박국',
        '스바냐', '학개', '스가랴', '말라기',
        '마태복음', '마가복음', '누가복음', '요한복음',
        '사도행전', '로마서', '고린도전서', '고린도후서',
        '갈라디아서', '에베소서', '빌립보서', '골로새서',
        '데살로니가전서', '데살로니가후서',
        '디모데전서', '디모데후서', '디도서', '빌레몬서',
        '히브리서', '야고보서',
        '베드로전서', '베드로후서',
        '요한일서', '요한이서', '요한삼서', '유다서',
        '요한계시록',
      ];
      for (final b in books) {
        final verses = svc.versesOf(b, 1);
        expect(verses.containsKey(1), isTrue, reason: '$b 1장 1절 필수');
        expect(verses[1]!.isNotEmpty, isTrue, reason: '$b 1장 1절 내용 비어선 안됨');
      }
    });
  });

  group('상태', () {
    test('load 전 호출 → StateError', () {
      final fresh = BibleTextService();
      expect(() => fresh.versesOf('창세기', 1), throwsStateError);
    });

    test('loadFromBooks 후 isLoaded=true', () {
      final fresh = BibleTextService();
      fresh.loadFromBooks({});
      expect(fresh.isLoaded, isTrue);
    });
  });
}
