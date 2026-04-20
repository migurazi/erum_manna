import 'package:flutter/material.dart';
import '../models/note.dart';
import '../models/reading.dart';
import '../models/schedule_day.dart';
import '../services/bible_text_service.dart';
import '../services/note_service.dart';
import '../services/progress_service.dart';
import 'bible_text_view.dart';
import 'memo_composer.dart';

/// 특정 연·일차의 읽기 목록을 체크박스·메모와 함께 표시하는 재사용 위젯.
///
/// 홈(오늘) 과 DayDetail(임의 날짜) 에서 공용으로 사용.
///
/// **소급/사전 체크 정책**: 과거·미래 날짜 모두 체크·메모 허용 (기획서-3 §3-2).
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
  late Map<String, bool> _checked;
  late Map<int, List<Note>> _notesByReading;

  /// readingIndex → 본문 펼쳐짐 여부. 초기값은 전부 펼침.
  late Map<int, bool> _expanded;

  @override
  void initState() {
    super.initState();
    _reloadChecked();
    _reloadNotes();
    // 본문은 기본 "접힘" — 긴 장(시 119 등) 스크롤 부담 회피.
    _expanded = {
      for (int i = 0; i < widget.scheduleDay.readings.length; i++) i: false,
    };
    // 서비스 변경 자동 반영 — 설정 초기화·다른 화면에서의 체크/메모 수정 등.
    widget.progressService.addListener(_onProgressChanged);
    widget.noteService.addListener(_onNotesChanged);
  }

  @override
  void didUpdateWidget(covariant DayView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.progressService != widget.progressService) {
      oldWidget.progressService.removeListener(_onProgressChanged);
      widget.progressService.addListener(_onProgressChanged);
    }
    if (oldWidget.noteService != widget.noteService) {
      oldWidget.noteService.removeListener(_onNotesChanged);
      widget.noteService.addListener(_onNotesChanged);
    }
    if (oldWidget.scheduleDay.day != widget.scheduleDay.day ||
        oldWidget.year != widget.year ||
        oldWidget.progressService != widget.progressService ||
        oldWidget.noteService != widget.noteService) {
      _reloadChecked();
      _reloadNotes();
    }
  }

  @override
  void dispose() {
    widget.progressService.removeListener(_onProgressChanged);
    widget.noteService.removeListener(_onNotesChanged);
    super.dispose();
  }

  void _onProgressChanged() {
    if (!mounted) return;
    setState(_reloadChecked);
  }

  void _onNotesChanged() {
    if (!mounted) return;
    setState(_reloadNotes);
  }

  void _reloadChecked() {
    _checked = {
      for (final r in widget.scheduleDay.readings)
        _cacheKey(r):
            widget.progressService.isChecked(widget.year, widget.scheduleDay.day, r),
    };
  }

  /// readingIndex → 해당 reading 의 메모 목록.
  void _reloadNotes() {
    _notesByReading = {
      for (int i = 0; i < widget.scheduleDay.readings.length; i++)
        i: widget.noteService
            .listByReading(widget.year, widget.scheduleDay.day, i),
    };
  }

  /// DayView 내부 전용 축약 키 — ProgressEntry.key 와 다름. 섞지 말 것.
  String _cacheKey(Reading r) =>
      '${r.book}_${r.chapterStart}_${r.chapterEnd}_${r.verseStart ?? 0}';

  Future<void> _toggle(Reading r) async {
    final key = _cacheKey(r);
    final wasChecked = _checked[key] ?? false;

    setState(() {
      _checked[key] = !wasChecked;
    });

    try {
      if (wasChecked) {
        await widget.progressService
            .uncheck(widget.year, widget.scheduleDay.day, r);
      } else {
        await widget.progressService
            .check(widget.year, widget.scheduleDay.day, r);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _checked[key] = wasChecked;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('체크 저장 중 문제가 발생했어요.')),
      );
    }
  }

  Future<void> _openMemoComposer({
    required int readingIndex,
    required Reading reading,
    Note? existing,
  }) async {
    final result = await showDialog<MemoComposerResult>(
      context: context,
      builder: (_) => MemoComposer(
        existing: existing,
        referenceLabel: reading.toDisplay(),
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
          reading: reading,
          body: result.body,
        );
      }
    } else if (result.isDelete && existing != null) {
      await widget.noteService.delete(existing.id);
    }

    if (mounted) {
      setState(() {
        _reloadNotes();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final day = widget.scheduleDay;
    final checkedCount = _checked.values.where((v) => v).length;
    final totalCount = day.readings.length;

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
                '$checkedCount / $totalCount',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (int i = 0; i < day.readings.length; i++)
            _ReadingRow(
              reading: day.readings[i],
              readingIndex: i,
              isChecked: _checked[_cacheKey(day.readings[i])] ?? false,
              onToggle: () => _toggle(day.readings[i]),
              notes: _notesByReading[i] ?? const [],
              isExpanded: _expanded[i] ?? true,
              onToggleExpand: () => setState(() {
                _expanded[i] = !(_expanded[i] ?? true);
              }),
              bibleTextService: widget.bibleTextService,
              onAddMemo: () => _openMemoComposer(
                readingIndex: i,
                reading: day.readings[i],
              ),
              onEditMemo: (note) => _openMemoComposer(
                readingIndex: i,
                reading: day.readings[i],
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
    required this.isChecked,
    required this.onToggle,
    required this.notes,
    required this.isExpanded,
    required this.onToggleExpand,
    required this.bibleTextService,
    required this.onAddMemo,
    required this.onEditMemo,
  });

  final Reading reading;
  final int readingIndex;
  final bool isChecked;
  final VoidCallback onToggle;
  final List<Note> notes;
  final bool isExpanded;
  final VoidCallback onToggleExpand;
  final BibleTextService bibleTextService;
  final VoidCallback onAddMemo;
  final void Function(Note note) onEditMemo;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: CheckboxListTile(
                  value: isChecked,
                  onChanged: (_) => onToggle(),
                  title: Text(reading.toDisplay()),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  dense: true,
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
              IconButton(
                icon: Icon(
                  notes.isEmpty ? Icons.note_add_outlined : Icons.sticky_note_2,
                  size: 20,
                ),
                color: notes.isEmpty ? Colors.black45 : Colors.amber.shade700,
                tooltip: notes.isEmpty ? '메모 추가' : '메모 ${notes.length}개',
                onPressed: onAddMemo,
              ),
            ],
          ),
          if (isExpanded)
            Padding(
              padding: const EdgeInsets.only(left: 16, top: 4),
              child: BibleTextView(
                reading: reading,
                bibleTextService: bibleTextService,
              ),
            ),
          if (notes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 16, top: 12),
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
                                    style: const TextStyle(
                                      color: Colors.black87,
                                      fontSize: 13,
                                    ),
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
      ),
    );
  }
}

// 저작권 표기는 홈 화면 하단·설정 화면으로 이동 예정 (M-3).
// DayView 마다 반복 표시는 피로감 유발.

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
