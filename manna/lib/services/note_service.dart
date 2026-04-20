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
    _box ??= await Hive.openBox<Map>(_boxName);
  }

  bool get isOpen => _box != null;
  int get count => _box?.length ?? 0;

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
    for (final raw in _box!.values) {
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

  /// 연도별 전체 메모 — createdAt 내림차순 (최신 우선, 모아보기 용).
  List<Note> listByYear(int year) {
    _requireOpen();
    final result = <Note>[];
    for (final raw in _box!.values) {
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
    for (final raw in _box!.values) {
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
    for (final raw in _box!.values) {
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
