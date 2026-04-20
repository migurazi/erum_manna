import 'dart:convert';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart' show rootBundle;

/// 성경 본문 조회 서비스.
///
/// **번들 번역**: 개역한글 1938판 (`assets/bible/krv_1938.json`, 5.1 MB).
/// 저작권: 1938 대한성서공회 발행, 법인 저작물 70년 경과로 **공개 도메인** (2009 만료).
/// 추후 개역개정(대한성서공회 공식 허가 후) 전환 시 JSON 교체 + [_bookCodes] 재사용.
///
/// **성능 (C-1 / M-1)**: 로드 시 5 MB JSON 파싱을 [compute] 로 별도 isolate 에
/// 위임하고, 한 번만 `Map<String, Map<int, Map<int, String>>>` 구조로 전처리해
/// 이후 조회는 단순 맵 룩업만 수행.
class BibleTextService {
  static const String _assetPath = 'assets/bible/krv_1938.json';

  /// 한글 책 이름 → JSON 내 영문 약어.
  static const Map<String, String> _bookCodes = {
    // OT
    '창세기': 'gn', '출애굽기': 'ex', '레위기': 'lv', '민수기': 'nm', '신명기': 'dt',
    '여호수아': 'js', '사사기': 'jud', '룻기': 'rt',
    '사무엘상': '1sm', '사무엘하': '2sm', '열왕기상': '1kgs', '열왕기하': '2kgs',
    '역대상': '1ch', '역대하': '2ch', '에스라': 'ezr', '느헤미야': 'ne', '에스더': 'et',
    '욥기': 'job', '시편': 'ps', '잠언': 'prv', '전도서': 'ec', '아가': 'so',
    '이사야': 'is', '예레미야': 'jr', '예레미야애가': 'lm', '에스겔': 'ez', '다니엘': 'dn',
    '호세아': 'ho', '요엘': 'jl', '아모스': 'am', '오바댜': 'ob', '요나': 'jn', '미가': 'mi',
    '나훔': 'na', '하박국': 'hk', '스바냐': 'zp', '학개': 'hg', '스가랴': 'zc', '말라기': 'ml',
    // NT
    '마태복음': 'mt', '마가복음': 'mk', '누가복음': 'lk', '요한복음': 'jo',
    '사도행전': 'act', '로마서': 'rm', '고린도전서': '1co', '고린도후서': '2co',
    '갈라디아서': 'gl', '에베소서': 'eph', '빌립보서': 'ph', '골로새서': 'cl',
    '데살로니가전서': '1ts', '데살로니가후서': '2ts',
    '디모데전서': '1tm', '디모데후서': '2tm', '디도서': 'tt', '빌레몬서': 'phm',
    '히브리서': 'hb', '야고보서': 'jm',
    '베드로전서': '1pe', '베드로후서': '2pe',
    '요한일서': '1jo', '요한이서': '2jo', '요한삼서': '3jo', '유다서': 'jd',
    '요한계시록': 're',
  };

  /// 전처리된 데이터 — code → chapter → verse → text.
  /// 로드 후에는 cast 체인 없이 O(1) 룩업.
  Map<String, Map<int, Map<int, String>>>? _parsed;

  /// 번들 에셋에서 1회 로드. 파싱은 별도 isolate (C-1).
  Future<void> load() async {
    if (_parsed != null) return;
    final raw = await rootBundle.loadString(_assetPath);
    _parsed = await compute(_parseInIsolate, raw);
  }

  /// 테스트·대체 주입용 — 이미 파싱한 raw JSON 을 직접 전달.
  /// books 맵 (code → {chapters: {n: {m: text}}}) 형태.
  void loadFromBooks(Map<String, dynamic> books) {
    _parsed = _transform(books);
  }

  /// isolate entry — top-level 또는 static 이어야 compute 에서 호출 가능.
  static Map<String, Map<int, Map<int, String>>> _parseInIsolate(String raw) {
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final books = (decoded['books'] as Map).cast<String, dynamic>();
    return _transform(books);
  }

  static Map<String, Map<int, Map<int, String>>> _transform(
      Map<String, dynamic> books) {
    final result = <String, Map<int, Map<int, String>>>{};
    books.forEach((code, bookNode) {
      if (bookNode is! Map) return;
      final chapters = bookNode['chapters'];
      if (chapters is! Map) return;
      final parsedChapters = <int, Map<int, String>>{};
      chapters.forEach((chKey, verses) {
        final chNum = int.tryParse(chKey.toString());
        if (chNum == null || verses is! Map) return;
        final parsedVerses = <int, String>{};
        verses.forEach((vKey, text) {
          final vNum = int.tryParse(vKey.toString());
          if (vNum != null && text is String) {
            parsedVerses[vNum] = _decodeEntities(text);
          }
        });
        if (parsedVerses.isNotEmpty) parsedChapters[chNum] = parsedVerses;
      });
      if (parsedChapters.isNotEmpty) result[code.toString()] = parsedChapters;
    });
    return result;
  }

  /// m0ty/bible-io-json 의 kor-krv-1938.json 은 `'` 를 `&#x27;` 로 HTML 이스케이프.
  /// 전체 본문에서 확인된 엔티티는 `&#x27;` 뿐이지만, 일반적인 5~6종은 방어적으로 처리.
  static String _decodeEntities(String input) {
    if (!input.contains('&')) return input;
    return input
        .replaceAll('&#x27;', "'")
        .replaceAll('&#39;', "'")
        .replaceAll('&quot;', '"')
        .replaceAll('&#x22;', '"')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&amp;', '&'); // 마지막: double-decoding 방지 (원본의 & 는 유지).
  }

  bool get isLoaded => _parsed != null;

  bool supports(String book) => _bookCodes.containsKey(book);

  /// 장 단위 조회 — (책, 장) → `{절번호: 본문}`. 존재하지 않으면 빈 맵.
  Map<int, String> versesOf(String book, int chapter) {
    _requireLoaded();
    final code = _bookCodes[book];
    if (code == null) return const {};
    return _parsed![code]?[chapter] ?? const {};
  }

  /// 장 범위 조회 — [chapterStart..chapterEnd] 를 포함해 리스트 반환.
  List<BibleChapter> chapterRange(String book, int chapterStart, int chapterEnd) {
    _requireLoaded();
    if (chapterEnd < chapterStart) return const [];
    final result = <BibleChapter>[];
    for (int c = chapterStart; c <= chapterEnd; c++) {
      final verses = versesOf(book, c);
      if (verses.isEmpty) continue;
      final keys = verses.keys.toList()..sort();
      result.add(BibleChapter(
        book: book,
        chapter: c,
        verses: [for (final k in keys) BibleVerse(verse: k, text: verses[k]!)],
      ));
    }
    return result;
  }

  /// 절 범위 조회 — 동일 장 내 [verseStart..verseEnd].
  /// **반환 타입 (M-2)**: chapterRange 와 일관되게 `List<BibleChapter>` (0 또는 1개).
  List<BibleChapter> verseRange(
    String book,
    int chapter,
    int verseStart,
    int verseEnd,
  ) {
    _requireLoaded();
    final all = versesOf(book, chapter);
    if (all.isEmpty) return const [];
    final verses = <BibleVerse>[];
    for (int v = verseStart; v <= verseEnd; v++) {
      final text = all[v];
      if (text != null) verses.add(BibleVerse(verse: v, text: text));
    }
    if (verses.isEmpty) return const [];
    return [BibleChapter(book: book, chapter: chapter, verses: verses)];
  }

  void _requireLoaded() {
    if (_parsed == null) {
      throw StateError('BibleTextService not loaded. Call load() first.');
    }
  }
}

class BibleChapter {
  final String book;
  final int chapter;
  final List<BibleVerse> verses;
  const BibleChapter({
    required this.book,
    required this.chapter,
    required this.verses,
  });
}

class BibleVerse {
  final int verse;
  final String text;
  const BibleVerse({required this.verse, required this.text});
}
