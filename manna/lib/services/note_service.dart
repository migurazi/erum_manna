import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:hive/hive.dart';
import '../models/note.dart';
import '../models/reading.dart';

/// 메모 CRUD — 기획서-3 §3-4, §4-3.
///
/// Hive Box 에 `Map<String, dynamic>` 형태로 저장.
/// id 는 Note.create 시 timestamp 기반으로 자동 생성.
///
/// **ChangeNotifier (C-2)**: create/update/delete/clearYear 시 변경 통지.
/// NotesScreen·DayView 가 구독하여 자동 갱신.
class NoteService extends ChangeNotifier {
  static const String defaultBoxName = 'notes';

  final String _boxName;
  Box<Map>? _box;

  NoteService({String boxName = defaultBoxName}) : _boxName = boxName;

  Future<void> load() async {
    if (_box != null) return;
    _box = await Hive.openBox<Map>(_boxName);
    // legacy note 마이그레이션 (C-2).
    // 장 단위 체크 도입 이전에 저장된 reading-range 메모(chapterStart≠chapterEnd)
    // 를 장 단위로 분해해 listByUnit 쿼리가 찾을 수 있게 변환.
    // 일회성 — 마이그레이션 flag 로 중복 실행 방지.
    await _migrateLegacyRangeNotes();
  }

  static const String _migrationFlagKey = '__migration_v2_chapters_split';

  /// Box<Map> 에는 primitive 저장 불가 — 맵으로 래핑.
  static const Map<String, dynamic> _migrationDoneFlag = {'done': true};

  Future<void> _migrateLegacyRangeNotes() async {
    if (_box == null) return;
    final existing = _box!.get(_migrationFlagKey);
    if (existing is Map && existing['done'] == true) return;

    final toAdd = <Note>[];
    final toDelete = <String>[];
    for (final key in _box!.keys) {
      if (key == _migrationFlagKey) continue;
      final raw = _box!.get(key);
      if (raw == null) continue;
      try {
        final n = Note.fromMap(raw);
        // verse-range 는 원본 유지 (시 119편 분할은 이미 unit).
        if (n.verseStart != null) continue;
        // 단일 장 이미 — 변환 불필요.
        if (n.chapterStart == n.chapterEnd) continue;
        // 범위 note → 각 장에 복제 생성 + 원본 삭제 표시.
        for (int c = n.chapterStart; c <= n.chapterEnd; c++) {
          final unit = Reading(book: n.book, chapterStart: c, chapterEnd: c);
          final split = Note.create(
            year: n.year,
            day: n.day,
            readingIndex: n.readingIndex,
            reading: unit,
            body: '[${n.chapterStart}-${n.chapterEnd}장] ${n.body}',
          );
          toAdd.add(split);
        }
        toDelete.add(n.id);
      } catch (_) {}
    }
    for (final n in toAdd) {
      await _box!.put(n.id, n.toMap());
    }
    await _box!.deleteAll(toDelete);
    await _box!.put(_migrationFlagKey, _migrationDoneFlag);
  }

  bool get isOpen => _box != null;
  /// 저장된 엔트리 개수 (마이그레이션 플래그 제외).
  int get count {
    final b = _box;
    if (b == null) return 0;
    var n = b.length;
    if (b.get(_migrationFlagKey) != null) n--;
    return n;
  }

  /// 신규 메모 생성. body 가 공백만 있으면 무시 (storage 오염 방지).
  Future<Note?> create({
    required int year,
    required int day,
    required int readingIndex,
    required Reading reading,
    required String body,
  }) async {
    _requireOpen();
    final trimmed = body.trim();
    if (trimmed.isEmpty) return null;
    final note = Note.create(
      year: year,
      day: day,
      readingIndex: readingIndex,
      reading: reading,
      body: trimmed,
    );
    await _box!.put(note.id, note.toMap());
    notifyListeners();
    return note;
  }

  /// 본문 수정. id 가 없거나 body 가 공백만이면 null 반환, 저장 안 함 (C-2).
  /// 삭제는 [delete] 경로를 명시적으로 사용해야 함.
  /// UI (MemoComposer) 는 저장 버튼 비활성화로 1차 방어 (C-1 참조).
  Future<Note?> update(String id, String newBody) async {
    _requireOpen();
    final raw = _box!.get(id);
    if (raw == null) return null;
    final trimmed = newBody.trim();
    if (trimmed.isEmpty) return null;
    final original = Note.fromMap(raw);
    final updated = original.copyWithBody(trimmed);
    await _box!.put(id, updated.toMap());
    notifyListeners();
    return updated;
  }

  Future<void> delete(String id) async {
    _requireOpen();
    await _box!.delete(id);
    notifyListeners();
  }

  Note? byId(String id) {
    _requireOpen();
    final raw = _box!.get(id);
    if (raw == null) return null;
    try {
      return Note.fromMap(raw);
    } catch (_) {
      return null;
    }
  }

  /// 특정 (year, day, readingIndex) 에 달린 메모들 — createdAt 오름차순.
  List<Note> listByReading(int year, int day, int readingIndex) {
    _requireOpen();
    final result = <Note>[];
    for (final entry in _box!.toMap().entries) {
      if (entry.key == _migrationFlagKey) continue;
      final raw = entry.value;
      try {
        final n = Note.fromMap(raw);
        if (n.year == year && n.day == day && n.readingIndex == readingIndex) {
          result.add(n);
        }
      } catch (_) {
        // 스키마 변경 내성.
      }
    }
    result.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return List.unmodifiable(result);
  }

  /// 특정 (year, day, 장 단위 unit) 에 달린 메모들.
  /// book + chapterStart + chapterEnd + verseStart 로 식별 — per-chapter 메모 지원.
  List<Note> listByUnit(int year, int day, Reading unit) {
    _requireOpen();
    final result = <Note>[];
    for (final entry in _box!.toMap().entries) {
      if (entry.key == _migrationFlagKey) continue;
      final raw = entry.value;
      try {
        final n = Note.fromMap(raw);
        if (n.year == year &&
            n.day == day &&
            n.book == unit.book &&
            n.chapterStart == unit.chapterStart &&
            n.chapterEnd == unit.chapterEnd &&
            n.verseStart == unit.verseStart) {
          result.add(n);
        }
      } catch (_) {}
    }
    result.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return List.unmodifiable(result);
  }

  /// 연도별 전체 메모 — createdAt 내림차순 (최신 우선, 모아보기 용).
  List<Note> listByYear(int year) {
    _requireOpen();
    final result = <Note>[];
    for (final entry in _box!.toMap().entries) {
      if (entry.key == _migrationFlagKey) continue;
      final raw = entry.value;
      try {
        final n = Note.fromMap(raw);
        if (n.year == year) result.add(n);
      } catch (_) {}
    }
    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(result);
  }

  /// 특정 날짜 (year, day) 에 달린 모든 메모 (reading index 무관).
  List<Note> listByDay(int year, int day) {
    _requireOpen();
    final result = <Note>[];
    for (final entry in _box!.toMap().entries) {
      if (entry.key == _migrationFlagKey) continue;
      final raw = entry.value;
      try {
        final n = Note.fromMap(raw);
        if (n.year == year && n.day == day) result.add(n);
      } catch (_) {}
    }
    result.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return List.unmodifiable(result);
  }

  /// 연도별 전체 삭제 (설정 "데이터 초기화").
  ///
  /// **참고 (L-5)**: fromMap 파싱 실패한 orphan 은 여기서 감지 불가 —
  /// year 정보를 읽을 수 없으므로 "해당 연도" 판단 자체가 안 됨. 스키마
  /// 마이그레이션 후 구버전 잔재는 별도 유지보수 루틴으로 정리해야 함.
  Future<void> clearYear(int year) async {
    _requireOpen();
    final idsToDelete = <String>[];
    for (final entry in _box!.toMap().entries) {
      if (entry.key == _migrationFlagKey) continue;
      final raw = entry.value;
      try {
        final n = Note.fromMap(raw);
        if (n.year == year) idsToDelete.add(n.id);
      } catch (_) {}
    }
    await _box!.deleteAll(idsToDelete);
    notifyListeners();
  }

  void _requireOpen() {
    if (_box == null) {
      throw StateError('NoteService not loaded. Call load() first.');
    }
  }
}
