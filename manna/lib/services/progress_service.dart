import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:hive/hive.dart';
import '../models/progress_entry.dart';
import '../models/reading.dart';

/// 체크 기록 CRUD 서비스 (Hive Box 기반).
///
/// Box 이름: `progress`. 값은 `Map<String, dynamic>` (ProgressEntry.toMap()).
/// TypeAdapter 대신 Map 직렬화를 사용하여 build_runner 의존성을 회피.
///
/// **ChangeNotifier (C-2)**: check/uncheck/clearYear 후 [notifyListeners] 호출.
/// UI 가 `addListener` 하여 자동 갱신 — 화면 간 수동 setState / ValueKey 트릭 제거.
class ProgressService extends ChangeNotifier {
  static const String defaultBoxName = 'progress';

  final String _boxName;
  Box<Map>? _box;

  ProgressService({String boxName = defaultBoxName}) : _boxName = boxName;

  /// Box 오픈. 이미 열려 있으면 no-op.
  /// Hive.init() 이 선행되어 있어야 함.
  /// **명명 통일**: ScheduleService.load() 와 일관된 `load()` 사용 (M-5).
  /// 레거시 `open()` 은 deprecated alias 로 유지.
  Future<void> load() async {
    _box ??= await Hive.openBox<Map>(_boxName);
  }

  /// @deprecated use [load] instead.
  @Deprecated('Use load() for API consistency with ScheduleService.')
  Future<void> open() => load();

  /// 테스트용 강제 교체.
  void overrideBoxForTest(Box<Map> box) {
    _box = box;
  }

  bool get isOpen => _box != null;

  /// 저장된 엔트리 개수 (테스트·디버그용).
  int get entryCount => _box?.length ?? 0;

  /// 해당 reading 이 체크 완료 상태인지.
  bool isChecked(int year, int day, Reading reading) {
    _requireOpen();
    final key = ProgressEntry.keyForReading(year: year, day: day, reading: reading);
    return _box!.containsKey(key);
  }

  /// 체크 등록. 이미 있으면 checkedAt 만 갱신 (UPSERT).
  Future<void> check(int year, int day, Reading reading) async {
    _requireOpen();
    final entry = ProgressEntry(
      year: year,
      day: day,
      book: reading.book,
      chapterStart: reading.chapterStart,
      chapterEnd: reading.chapterEnd,
      verseStart: reading.verseStart,
      verseEnd: reading.verseEnd,
      checkedAt: DateTime.now(),
    );
    await _box!.put(entry.key, entry.toMap());
    notifyListeners();
  }

  /// 체크 해제.
  Future<void> uncheck(int year, int day, Reading reading) async {
    _requireOpen();
    final key = ProgressEntry.keyForReading(year: year, day: day, reading: reading);
    await _box!.delete(key);
    notifyListeners();
  }

  /// 해당 연도·일차의 모든 체크 엔트리 조회.
  /// fromMap 파싱 실패한 엔트리는 skip (스키마 변경 내성, M-1).
  List<ProgressEntry> entriesForDay(int year, int day) {
    _requireOpen();
    final prefix = '${year}_${day}_';
    final result = <ProgressEntry>[];
    for (final k in _box!.keys) {
      if (k is! String || !k.startsWith(prefix)) continue;
      final raw = _box!.get(k);
      if (raw == null) continue;
      try {
        result.add(ProgressEntry.fromMap(raw));
      } catch (_) {
        // 미래 스키마 변경 시 파싱 실패 가능 — 조용히 skip.
      }
    }
    return List.unmodifiable(result);
  }

  /// 해당 연도·일차의 readings 중 몇 개가 체크되었는지.
  int checkedCountForDay(int year, int day, List<Reading> readings) {
    _requireOpen();
    return readings.where((r) => isChecked(year, day, r)).length;
  }

  /// 해당 연도의 모든 체크 엔트리 (통계 집계용).
  /// prefix 매칭 + fromMap 후 **entry.year 재확인** 으로 안전성 강화 (M-3).
  List<ProgressEntry> allEntriesForYear(int year) {
    _requireOpen();
    final yearStr = year.toString();
    final result = <ProgressEntry>[];
    for (final k in _box!.keys) {
      if (k is! String) continue;
      final underscoreIdx = k.indexOf('_');
      if (underscoreIdx <= 0) continue;
      if (k.substring(0, underscoreIdx) != yearStr) continue;
      final raw = _box!.get(k);
      if (raw == null) continue;
      try {
        final entry = ProgressEntry.fromMap(raw);
        // 2차 검증 — 책 이름에 '_' 포함 등 엣지 대비.
        if (entry.year != year) continue;
        result.add(entry);
      } catch (_) {
        // 스키마 변경 내성.
      }
    }
    return List.unmodifiable(result);
  }

  /// 연도별 전체 초기화 (설정 "데이터 초기화" 에서 사용).
  /// prefix startsWith 매칭의 prefix overlap (year=2 vs 20) 취약성 회피를 위해
  /// 키 파싱 후 실제 year 필드를 비교 (M-2).
  Future<void> clearYear(int year) async {
    _requireOpen();
    final yearStr = year.toString();
    final keysToDelete = <dynamic>[];
    for (final k in _box!.keys) {
      if (k is! String) continue;
      // 키 포맷: "${year}_${day}_${book}_..." — 첫 '_' 앞이 정확한 year 와 일치해야 함.
      final underscoreIdx = k.indexOf('_');
      if (underscoreIdx <= 0) continue;
      if (k.substring(0, underscoreIdx) != yearStr) continue;
      keysToDelete.add(k);
    }
    await _box!.deleteAll(keysToDelete);
    notifyListeners();
  }

  void _requireOpen() {
    if (_box == null) {
      throw StateError('ProgressService not opened. Call open() first.');
    }
  }
}
