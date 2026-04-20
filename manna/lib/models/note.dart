import 'reading.dart';

/// 메모 1건 — 기획서-3 §3-4, §4-3.
///
/// **부착 단위: reading** (한 날짜 내 여러 reading 각각 별도 메모 가능).
/// Cascade 로 day 내용이 바뀌어도 본문(book/chapter) 사본을 함께 저장해
/// "그때 그 본문" 에 연결 유지.
///
/// id = `{microsecondsSinceEpoch}_{sequence}` — 같은 마이크로초 내 여러 건
/// 생성(연속 create 루프 등) 시에도 시퀀스로 uniqueness 보장.
class Note {
  final String id;

  final int year;
  final int day;

  /// schedule.json readings[] 배열 내 인덱스.
  /// **주의 (M-3)**: 스케줄 재배포로 readings 순서가 바뀌면 이 인덱스는
  /// stale 이 된다. book/chapter 사본은 유지되므로 표시는 맞지만,
  /// `listByReading(year, day, readingIndex)` 쿼리 결과는 틀릴 수 있음.
  /// 장기적으로는 book+chapter 기반 복합 식별자로 전환 권장.
  final int readingIndex;

  /// 본문 정보 사본 (Cascade 내구성 — 기획서-3 §4-3).
  final String book;
  final int chapterStart;
  final int chapterEnd;
  final int? verseStart;
  final int? verseEnd;

  final String body;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Note({
    required this.id,
    required this.year,
    required this.day,
    required this.readingIndex,
    required this.book,
    required this.chapterStart,
    required this.chapterEnd,
    this.verseStart,
    this.verseEnd,
    required this.body,
    required this.createdAt,
    required this.updatedAt,
  });

  /// 프로세스 내 전역 시퀀스 — 동일 마이크로초 충돌 방지용.
  static int _sequence = 0;

  /// reading 정보와 본문으로 신규 Note 생성 (id/시간 자동).
  factory Note.create({
    required int year,
    required int day,
    required int readingIndex,
    required Reading reading,
    required String body,
  }) {
    final now = DateTime.now();
    final seq = _sequence++;
    return Note(
      id: '${now.microsecondsSinceEpoch}_$seq',
      year: year,
      day: day,
      readingIndex: readingIndex,
      book: reading.book,
      chapterStart: reading.chapterStart,
      chapterEnd: reading.chapterEnd,
      verseStart: reading.verseStart,
      verseEnd: reading.verseEnd,
      body: body,
      createdAt: now,
      updatedAt: now,
    );
  }

  /// body 를 교체한 새 인스턴스 (updatedAt 자동 갱신).
  Note copyWithBody(String newBody) {
    return Note(
      id: id,
      year: year,
      day: day,
      readingIndex: readingIndex,
      book: book,
      chapterStart: chapterStart,
      chapterEnd: chapterEnd,
      verseStart: verseStart,
      verseEnd: verseEnd,
      body: newBody,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'year': year,
        'day': day,
        'reading_index': readingIndex,
        'book': book,
        'chapter_start': chapterStart,
        'chapter_end': chapterEnd,
        if (verseStart != null) 'verse_start': verseStart,
        if (verseEnd != null) 'verse_end': verseEnd,
        'body': body,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory Note.fromMap(Map<dynamic, dynamic> m) {
    int asInt(dynamic v) => (v as num).toInt();
    int? asIntOrNull(dynamic v) => v == null ? null : (v as num).toInt();
    return Note(
      id: m['id'] as String,
      year: asInt(m['year']),
      day: asInt(m['day']),
      readingIndex: asInt(m['reading_index']),
      book: m['book'] as String,
      chapterStart: asInt(m['chapter_start']),
      chapterEnd: asInt(m['chapter_end']),
      verseStart: asIntOrNull(m['verse_start']),
      verseEnd: asIntOrNull(m['verse_end']),
      body: m['body'] as String,
      createdAt: DateTime.parse(m['created_at'] as String),
      updatedAt: DateTime.parse(m['updated_at'] as String),
    );
  }

  /// 본문 표시 — Reading.toDisplay() 와 같은 포맷.
  String referenceDisplay() {
    if (verseStart != null && verseEnd != null) {
      return '$book $chapterStart편 $verseStart-$verseEnd절';
    }
    if (chapterStart == chapterEnd) {
      return '$book $chapterStart장';
    }
    return '$book $chapterStart-$chapterEnd장';
  }
}
