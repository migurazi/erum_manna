import 'reading.dart';

/// 체크 완료된 읽기 1건 (기획서-3 §4-2).
///
/// **복합 키 설계**:
/// `(year, day, book, chapterStart, chapterEnd, verseStart ?? 0)` 을 연결한 문자열.
/// 한 reading 을 특정하기 위해 day 번호와 본문 범위를 모두 포함.
/// Cascade 로 day 의 본문이 바뀌어도 **"그때 그 본문을 읽었다"** 는 기록이 남도록
/// 본문 정보(book/chapter) 를 키에 포함시키고 값에도 복제 저장한다.
class ProgressEntry {
  final int year;
  final int day;
  final String book;
  final int chapterStart;
  final int chapterEnd;
  final int? verseStart;
  final int? verseEnd;
  final DateTime checkedAt;

  const ProgressEntry({
    required this.year,
    required this.day,
    required this.book,
    required this.chapterStart,
    required this.chapterEnd,
    this.verseStart,
    this.verseEnd,
    required this.checkedAt,
  });

  /// Hive Box 저장 키. 복합 필드를 `_` 로 연결.
  /// verseStart 가 null 이면 0 으로 보정해 key 포맷 고정 길이 유지.
  String get key => buildKey(
        year: year,
        day: day,
        book: book,
        chapterStart: chapterStart,
        chapterEnd: chapterEnd,
        verseStart: verseStart,
      );

  /// Reading 과 날짜 정보로부터 키를 계산 (저장하지 않고 조회 용도).
  static String buildKey({
    required int year,
    required int day,
    required String book,
    required int chapterStart,
    required int chapterEnd,
    int? verseStart,
  }) {
    return '${year}_${day}_${book}_${chapterStart}_${chapterEnd}_${verseStart ?? 0}';
  }

  /// Reading 을 기반으로 key 생성 (호출부 편의용).
  static String keyForReading({
    required int year,
    required int day,
    required Reading reading,
  }) {
    return buildKey(
      year: year,
      day: day,
      book: reading.book,
      chapterStart: reading.chapterStart,
      chapterEnd: reading.chapterEnd,
      verseStart: reading.verseStart,
    );
  }

  Map<String, dynamic> toMap() => {
        'year': year,
        'day': day,
        'book': book,
        'chapter_start': chapterStart,
        'chapter_end': chapterEnd,
        if (verseStart != null) 'verse_start': verseStart,
        if (verseEnd != null) 'verse_end': verseEnd,
        'checked_at': checkedAt.toIso8601String(),
      };

  factory ProgressEntry.fromMap(Map<dynamic, dynamic> m) {
    int asInt(dynamic v) => (v as num).toInt();
    int? asIntOrNull(dynamic v) => v == null ? null : (v as num).toInt();
    return ProgressEntry(
      year: asInt(m['year']),
      day: asInt(m['day']),
      book: m['book'] as String,
      chapterStart: asInt(m['chapter_start']),
      chapterEnd: asInt(m['chapter_end']),
      verseStart: asIntOrNull(m['verse_start']),
      verseEnd: asIntOrNull(m['verse_end']),
      checkedAt: DateTime.parse(m['checked_at'] as String),
    );
  }

  @override
  String toString() => 'ProgressEntry($key, at=$checkedAt)';
}
