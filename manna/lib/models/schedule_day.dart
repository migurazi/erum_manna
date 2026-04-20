import 'package:flutter/foundation.dart' show listEquals;
import 'reading.dart';

/// 하루치 읽기 스케줄 (schedule.json 의 엔트리 1개에 대응).
///
/// [day] 는 1~365 (평년) 또는 1~366 (윤년 12/31 감사 묵상일).
/// [leapOnly] 가 true 면 윤년 전용 특수일 (day 366 = 시 150편 단독).
class ScheduleDay {
  /// 연중 일차. 1월 1일 = 1.
  final int day;

  /// "MM-DD" 포맷 (예: "04-19"). 연도 무관한 월·일 식별자.
  final String dateMmdd;

  /// 요일 한글 1글자 ("월"~"일"). day 366 은 연도마다 달라 "*" sentinel.
  final String weekday;

  /// 해당 일차 읽을 본문 목록. OT/NT + 시편 등이 순서대로 들어감.
  /// 복수 권 병합일(12/25 요이+요삼+유 등) 은 여러 Reading 으로 표현.
  final List<Reading> readings;

  /// 윤년 전용 특수일 플래그. true 면 평년에는 UI 에서 이 엔트리 스킵.
  final bool leapOnly;

  /// 특별일 타이틀 (예: "감사 묵상일"). 평상시에는 null.
  final String? title;

  const ScheduleDay({
    required this.day,
    required this.dateMmdd,
    required this.weekday,
    required this.readings,
    this.leapOnly = false,
    this.title,
  });

  factory ScheduleDay.fromJson(Map<String, dynamic> json) {
    return ScheduleDay(
      day: (json['day'] as num).toInt(),
      dateMmdd: json['date_mmdd'] as String,
      weekday: json['weekday'] as String,
      readings: (json['readings'] as List<dynamic>)
          .map((e) => Reading.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      leapOnly: (json['leap_only'] as bool?) ?? false,
      title: json['title'] as String?,
    );
  }

  /// Cascade 서비스 등에서 readings 를 교체한 새 인스턴스 생성 (M-5).
  ScheduleDay copyWith({
    int? day,
    String? dateMmdd,
    String? weekday,
    List<Reading>? readings,
    bool? leapOnly,
    String? title,
  }) {
    return ScheduleDay(
      day: day ?? this.day,
      dateMmdd: dateMmdd ?? this.dateMmdd,
      weekday: weekday ?? this.weekday,
      readings: readings ?? this.readings,
      leapOnly: leapOnly ?? this.leapOnly,
      title: title ?? this.title,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScheduleDay &&
          other.day == day &&
          other.dateMmdd == dateMmdd &&
          other.weekday == weekday &&
          other.leapOnly == leapOnly &&
          other.title == title &&
          listEquals(other.readings, readings);

  @override
  int get hashCode =>
      Object.hash(day, dateMmdd, weekday, leapOnly, title, Object.hashAll(readings));

  @override
  String toString() => 'ScheduleDay(day=$day, $dateMmdd, ${readings.length} readings)';
}
