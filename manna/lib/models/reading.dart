/// 하루 읽기 항목 1건.
///
/// schedule.json 의 `readings[]` 엔트리 한 개에 대응.
/// 일반 장 범위(예: 창 1~3) 는 [chapterStart]/[chapterEnd] 만 사용.
/// 시편 119편 처럼 절 단위 분할이 필요한 경우 [verseStart]/[verseEnd] 가 함께 들어감.
///
/// 불변(immutable). equality 는 모든 필드 값 기반.
class Reading {
  final String book;
  final int chapterStart;
  final int chapterEnd;

  /// 절 단위 분할 — 시 119편(176절) 을 6일에 걸쳐 32절씩 읽는 케이스 전용.
  /// null 이면 장 전체를 읽는 일반 케이스.
  final int? verseStart;
  final int? verseEnd;

  const Reading({
    required this.book,
    required this.chapterStart,
    required this.chapterEnd,
    this.verseStart,
    this.verseEnd,
  });

  /// 절 단위 분할 여부.
  bool get hasVerseRange => verseStart != null && verseEnd != null;

  /// 표시용 문자열.
  /// - 일반: "사무엘하 6-8장"
  /// - 단일장: "빌립보서 1-4장" (같은 처리 — 범위로 일관)
  /// - 절 분할: "시편 119편 1-32절"
  String toDisplay() {
    if (hasVerseRange) {
      return '$book $chapterStart편 $verseStart-$verseEnd절';
    }
    if (chapterStart == chapterEnd) {
      return '$book $chapterStart장';
    }
    return '$book $chapterStart-$chapterEnd장';
  }

  factory Reading.fromJson(Map<String, dynamic> json) {
    // int/double 양쪽 지원 — Python 외부 소스 JSON 이 1.0 처럼 올 수 있음 방어 (M-2).
    int asInt(dynamic v) => (v as num).toInt();
    int? asIntOrNull(dynamic v) => v == null ? null : (v as num).toInt();

    return Reading(
      book: json['book'] as String,
      chapterStart: asInt(json['chapter_start']),
      chapterEnd: asInt(json['chapter_end']),
      verseStart: asIntOrNull(json['verse_start']),
      verseEnd: asIntOrNull(json['verse_end']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'book': book,
      'chapter_start': chapterStart,
      'chapter_end': chapterEnd,
      if (verseStart != null) 'verse_start': verseStart,
      if (verseEnd != null) 'verse_end': verseEnd,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Reading &&
          other.book == book &&
          other.chapterStart == chapterStart &&
          other.chapterEnd == chapterEnd &&
          other.verseStart == verseStart &&
          other.verseEnd == verseEnd;

  @override
  int get hashCode => Object.hash(book, chapterStart, chapterEnd, verseStart, verseEnd);

  @override
  String toString() => 'Reading(${toDisplay()})';
}
