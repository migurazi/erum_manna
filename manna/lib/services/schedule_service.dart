import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import '../models/schedule_day.dart';

/// `assets/schedule.json` 을 1회 로드하여 메모리에 보유하고
/// day 번호로 조회하는 서비스.
///
/// - 스케줄은 불변 에셋 (재생성은 Python 스크립트가 담당).
/// - 윤년 365/366 구분은 호출자 책임 (isLeapYear 유틸 제공).
///
/// 사용 예:
/// ```dart
/// final svc = ScheduleService();
/// await svc.load();
/// final today = svc.forToday(DateTime.now());
/// ```
class ScheduleService {
  static const String _assetPath = 'assets/schedule.json';

  List<ScheduleDay>? _days;

  /// 에셋에서 1회 로드. 이미 로드된 경우 no-op.
  Future<void> load() async {
    if (_days != null) return;
    final raw = await rootBundle.loadString(_assetPath);
    final list = jsonDecode(raw) as List<dynamic>;
    _days = list
        .map((e) => ScheduleDay.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
  }

  /// 테스트·대체 주입용. 미리 파싱한 JSON 문자열로 로드.
  void loadFromJsonString(String jsonStr) {
    final list = jsonDecode(jsonStr) as List<dynamic>;
    _days = list
        .map((e) => ScheduleDay.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
  }

  bool get isLoaded => _days != null;

  /// 로드된 전체 엔트리 수 (평년 365 또는 366).
  int get totalDays => _days?.length ?? 0;

  /// [day] 번 엔트리 반환. 1-indexed.
  /// day 가 범위 밖이면 null.
  ScheduleDay? forDay(int day) {
    final list = _days;
    if (list == null) {
      throw StateError('ScheduleService not loaded. Call load() first.');
    }
    if (day < 1 || day > list.length) return null;
    return list[day - 1];
  }

  /// 특정 날짜에 대응하는 스케줄 반환.
  ///
  /// - 평년: 1월 1일 = day 1, 12월 31일 = day 365
  /// - 윤년: 12월 31일은 day 366 (감사 묵상일, leap_only=true)
  ///
  /// 로드된 스케줄이 365일만 있고 현재가 윤년 12/31이면 null.
  /// (호출자가 UI에서 fallback 처리)
  ScheduleDay? forToday(DateTime date) {
    final day = dayOfYearFor(date);
    return forDay(day);
  }

  /// 주어진 날짜의 연중 일차 계산.
  /// 1월 1일 = 1. 윤년 12/31 = 366.
  static int dayOfYearFor(DateTime date) {
    final yearStart = DateTime(date.year, 1, 1);
    return date.difference(yearStart).inDays + 1;
  }

  /// 해당 연도가 윤년인지.
  /// 그레고리력 표준 규칙: 4 배수, 단 100 배수는 제외, 400 배수는 다시 포함.
  static bool isLeapYear(int year) {
    if (year % 400 == 0) return true;
    if (year % 100 == 0) return false;
    return year % 4 == 0;
  }
}
