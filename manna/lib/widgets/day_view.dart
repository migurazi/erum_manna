import 'package:flutter/material.dart';
import '../models/note.dart';
import '../models/reading.dart';
import '../models/schedule_day.dart';
import '../services/bible_text_service.dart';
import '../services/note_service.dart';
import '../services/progress_service.dart';
import 'bible_text_view.dart';
import 'memo_composer.dart';

/// DayView — 오늘(또는 특정 날짜) 읽기 표시 + 체크 + 메모.
///
/// **체크·메모 단위**: 장(chapter). 창 1-3 → 창1, 창2, 창3 각각 독립 체크·메모.
/// 시 119 절 분할(시 119:1~32) 처럼 verse-range 인 reading 은 단일 unit.
class DayView extends StatefulWidget {
  const DayView({
    super.key,
    required this.scheduleDay,
    required this.progressService,
    required this.noteService,
    required this.bibleTextService,
    required this.year,
    this.headerDate,
    this.isFuture = false,
  });

  final ScheduleDay scheduleDay;
  final ProgressService progressService;
  final NoteService noteService;
  final BibleTextService bibleTextService;
  final int year;
  final DateTime? headerDate;
  final bool isFuture;

  @override
  State<DayView> createState() => _DayViewState();
}

class _DayViewState extends State<DayView> {
  /// readingIndex → 본문 펼쳐짐 여부.
  late Map<int, bool> _expanded;

  /// unit 키 → 체크 여부 캐시 (C-1). setState 한 번에 한 번만 isChecked 조회.
  Map<String, bool> _checkCache = {};

  /// unit 키 → 메모 목록 캐시 (C-1). listByUnit 전체 스캔을 build 당 1회로.
  Map<String, List<Note>> _notesCache = {};

  @override
  void initState() {
    super.initState();
    _expanded = {
      for (int i = 0; i < widget.scheduleDay.readings.length; i++) i: false,
    };
    widget.progressService.addListener(_onChanged);
    widget.noteService.addListener(_onChanged);
    _recomputeCaches();
  }

  @override
  void didUpdateWidget(covariant DayView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.progressService != widget.progressService) {
      oldWidget.progressService.removeListener(_onChanged);
      widget.progressService.addListener(_onChanged);
    }
    if (oldWidget.noteService != widget.noteService) {
      oldWidget.noteService.removeListener(_onChanged);
      widget.noteService.addListener(_onChanged);
    }
  }

  @override
  void dispose() {
    widget.progressService.removeListener(_onChanged);
    widget.noteService.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (!mounted) return;
    setState(_recomputeCaches);
  }

  /// unit 키 표준 — book+chapter+verse 조합.
  String _unitKey(Reading u) =>
      '${u.book}_${u.chapterStart}_${u.chapterEnd}_${u.verseStart ?? 0}';

  /// progress/notes 캐시 일괄 재계산.
  void _recomputeCaches() {
    final check = <String, bool>{};
    final notes = <String, List<Note>>{};
    for (final r in widget.scheduleDay.readings) {
      for (final u in _unitsForReading(r)) {
        final k = _unitKey(u);
        check[k] = widget.progressService
            .isChecked(widget.year, widget.scheduleDay.day, u);
        notes[k] = widget.noteService
            .listByUnit(widget.year, widget.scheduleDay.day, u);
      }
    }
    _checkCache = check;
    _notesCache = notes;
  }

  /// Reading 을 장 단위 unit 리스트로 분해.
  List<Reading> _unitsForReading(Reading r) {
    if (r.hasVerseRange) return [r];
    return [
      for (int c = r.chapterStart; c <= r.chapterEnd; c++)
        Reading(book: r.book, chapterStart: c, chapterEnd: c),
    ];
  }

  int get _totalUnits => _checkCache.length;
  int get _checkedUnits => _checkCache.values.where((v) => v).length;

  Future<void> _toggle(Reading unit) async {
    final wasChecked = widget.progressService
        .isChecked(widget.year, widget.scheduleDay.day, unit);
    try {
      if (wasChecked) {
        await widget.progressService
            .uncheck(widget.year, widget.scheduleDay.day, unit);
      } else {
        await widget.progressService
            .check(widget.year, widget.scheduleDay.day, unit);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('체크 저장 중 문제가 발생했어요.')),
      );
    }
  }

  Future<void> _openMemoComposer({
    required int readingIndex,
    required Reading unit,
    Note? existing,
  }) async {
    final result = await showDialog<MemoComposerResult>(
      context: context,
      builder: (_) => MemoComposer(
        existing: existing,
        referenceLabel: unit.toDisplay(),
      ),
    );
    if (result == null || !mounted) return;

    if (result.isSave) {
      if (existing != null) {
        await widget.noteService.update(existing.id, result.body);
      } else {
        await widget.noteService.create(
          year: widget.year,
          day: widget.scheduleDay.day,
          readingIndex: readingIndex,
          reading: unit, // 장 단위 unit 그대로 기록 — per-chapter 메모.
          body: result.body,
        );
      }
    } else if (result.isDelete && existing != null) {
      await widget.noteService.delete(existing.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final day = widget.scheduleDay;

    final dateLabel = widget.headerDate != null
        ? '${widget.headerDate!.year}년 ${widget.headerDate!.month}월 ${widget.headerDate!.day}일 ${day.weekday}요일'
        : '${day.dateMmdd} (${day.weekday})';

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(dateLabel, style: Theme.of(context).textTheme.bodyMedium),
              if (widget.isFuture) ...[
                const SizedBox(width: 8),
                const _FutureBadge(),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(
            day.title != null ? '${day.day}일차 · ${day.title}' : '${day.day}일차',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Text('오늘의 만나', style: Theme.of(context).textTheme.titleLarge),
              const Spacer(),
              Text(
                '$_checkedUnits / $_totalUnits',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (int i = 0; i < day.readings.length; i++)
            _ReadingRow(
              reading: day.readings[i],
              readingIndex: i,
              units: _unitsForReading(day.readings[i]),
              isExpanded: _expanded[i] ?? false,
              onToggleExpand: () => setState(() {
                _expanded[i] = !(_expanded[i] ?? false);
              }),
              bibleTextService: widget.bibleTextService,
              isUnitChecked: (u) => _checkCache[_unitKey(u)] ?? false,
              onToggleUnit: _toggle,
              notesForUnit: (u) => _notesCache[_unitKey(u)] ?? const [],
              onAddMemoForUnit: (u) => _openMemoComposer(
                readingIndex: i,
                unit: u,
              ),
              onEditMemoForUnit: (u, note) => _openMemoComposer(
                readingIndex: i,
                unit: u,
                existing: note,
              ),
            ),
        ],
      ),
    );
  }
}

class _ReadingRow extends StatelessWidget {
  const _ReadingRow({
    required this.reading,
    required this.readingIndex,
    required this.units,
    required this.isExpanded,
    required this.onToggleExpand,
    required this.bibleTextService,
    required this.isUnitChecked,
    required this.onToggleUnit,
    required this.notesForUnit,
    required this.onAddMemoForUnit,
    required this.onEditMemoForUnit,
  });

  final Reading reading;
  final int readingIndex;
  final List<Reading> units;
  final bool isExpanded;
  final VoidCallback onToggleExpand;
  final BibleTextService bibleTextService;
  final bool Function(Reading unit) isUnitChecked;
  final void Function(Reading unit) onToggleUnit;
  final List<Note> Function(Reading unit) notesForUnit;
  final void Function(Reading unit) onAddMemoForUnit;
  final void Function(Reading unit, Note note) onEditMemoForUnit;

  @override
  Widget build(BuildContext context) {
    // 단일 장 reading 은 unit label 과 같으므로 헤더 제거 — 중복 표시 회피 (M-2).
    final showRangeHeader = units.length > 1;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showRangeHeader)
            Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      reading.toDisplay(),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(
                    isExpanded ? Icons.unfold_less : Icons.unfold_more,
                    size: 20,
                    color: Colors.black45,
                  ),
                  tooltip: isExpanded ? '본문 접기' : '본문 펼치기',
                  onPressed: onToggleExpand,
                ),
              ],
            ),
          // 단위별 세트: 본문(펼침시) → 체크+메모버튼 → 메모 목록.
          Padding(
            padding: EdgeInsets.only(left: showRangeHeader ? 8 : 0),
            child: Column(
              children: [
                for (final u in units)
                  _UnitBlock(
                    unit: u,
                    unitLabel: u.toDisplay(), // M-3: 중복 로직 제거
                    isExpanded: isExpanded,
                    isChecked: isUnitChecked(u),
                    bibleTextService: bibleTextService,
                    notes: notesForUnit(u),
                    showInlineExpandToggle: !showRangeHeader,
                    onToggleExpand: onToggleExpand,
                    onToggleCheck: () => onToggleUnit(u),
                    onAddMemo: () => onAddMemoForUnit(u),
                    onEditMemo: (note) => onEditMemoForUnit(u, note),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 단일 장(unit) 블록 — 본문 + 체크 + 메모.
class _UnitBlock extends StatelessWidget {
  const _UnitBlock({
    required this.unit,
    required this.unitLabel,
    required this.isExpanded,
    required this.isChecked,
    required this.bibleTextService,
    required this.notes,
    required this.showInlineExpandToggle,
    required this.onToggleExpand,
    required this.onToggleCheck,
    required this.onAddMemo,
    required this.onEditMemo,
  });

  final Reading unit;
  final String unitLabel;
  final bool isExpanded;
  final bool isChecked;
  final BibleTextService bibleTextService;
  final List<Note> notes;
  final bool showInlineExpandToggle;
  final VoidCallback onToggleExpand;
  final VoidCallback onToggleCheck;
  final VoidCallback onAddMemo;
  final void Function(Note note) onEditMemo;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isExpanded)
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: BibleTextView(
              reading: unit,
              bibleTextService: bibleTextService,
            ),
          ),
        // 체크 + (단일장일 때만) 펼치기 + 메모 버튼 한 줄.
        Row(
          children: [
            Expanded(
              child: CheckboxListTile(
                value: isChecked,
                onChanged: (_) => onToggleCheck(),
                title: Text(unitLabel),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                dense: true,
                visualDensity: VisualDensity.compact,
              ),
            ),
            if (showInlineExpandToggle)
              IconButton(
                icon: Icon(
                  isExpanded ? Icons.unfold_less : Icons.unfold_more,
                  size: 20,
                  color: Colors.black45,
                ),
                tooltip: isExpanded ? '본문 접기' : '본문 펼치기',
                onPressed: onToggleExpand,
              ),
            IconButton(
              icon: Icon(
                notes.isEmpty ? Icons.note_add_outlined : Icons.sticky_note_2,
                size: 20,
              ),
              color: notes.isEmpty ? Colors.black45 : Colors.amber.shade700,
              tooltip: notes.isEmpty ? '이 장 메모' : '메모 ${notes.length}개',
              onPressed: onAddMemo,
            ),
          ],
        ),
        if (notes.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 16, bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: notes
                  .map((n) => InkWell(
                        onTap: () => onEditMemo(n),
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade50,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.amber.shade200),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.sticky_note_2,
                                  size: 14, color: Colors.amber),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  n.body,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(color: Colors.black87),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ))
                  .toList(growable: false),
            ),
          ),
      ],
    );
  }
}

class _FutureBadge extends StatelessWidget {
  const _FutureBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.amber.shade100,
        borderRadius: BorderRadius.circular(4),
      ),
      child: const Text(
        '미리 읽음',
        style: TextStyle(fontSize: 11, color: Colors.black87),
      ),
    );
  }
}
