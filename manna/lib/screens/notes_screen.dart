import 'package:flutter/material.dart';
import '../models/note.dart';
import '../services/bible_text_service.dart';
import '../services/note_service.dart';
import '../services/progress_service.dart';
import '../services/schedule_service.dart';
import 'day_detail_screen.dart';

/// 메모 모아보기 — 기획서-3 §3-4.
///
/// 현재 연도의 모든 메모를 최신순 타임라인으로 렌더링.
/// 각 메모 탭 → 해당 날짜 상세 화면으로 이동 (DayDetailScreen).
class NotesScreen extends StatefulWidget {
  const NotesScreen({
    super.key,
    required this.scheduleService,
    required this.progressService,
    required this.noteService,
    required this.bibleTextService,
  });

  final ScheduleService scheduleService;
  final ProgressService progressService;
  final NoteService noteService;
  final BibleTextService bibleTextService;

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  late List<Note> _notes;

  @override
  void initState() {
    super.initState();
    _reload();
    widget.noteService.addListener(_onNotesChanged);
  }

  @override
  void dispose() {
    widget.noteService.removeListener(_onNotesChanged);
    super.dispose();
  }

  void _onNotesChanged() {
    if (!mounted) return;
    setState(_reload);
  }

  /// TODO: 연도 드롭다운 또는 좌우 화살표로 이전 연도 탐색 기능 추가.
  /// 현재는 올해 메모만 노출 — 연도 전환 시점(1/1) 에 이전 연도 메모 접근 불가.
  void _reload() {
    final year = DateTime.now().year;
    _notes = widget.noteService.listByYear(year);
  }

  Future<void> _openDay(Note n) async {
    // day → 해당 연도 날짜로 역계산.
    // day 번호는 1~366, year+day 로 DateTime 복원 (day 366 은 윤년 12/31).
    final date = _dayToDate(n.year, n.day);
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => DayDetailScreen(
        date: date,
        scheduleService: widget.scheduleService,
        progressService: widget.progressService,
        noteService: widget.noteService,
        bibleTextService: widget.bibleTextService,
      ),
    ));
    if (mounted) setState(_reload);
  }

  /// day_of_year → DateTime.
  /// `DateTime(year, 1, day)` overflow 로 평년에서 day=366 이 다음 해 1/1 로
  /// 밀리는 문제(M-1) 회피 — `add(Duration(days: ...))` 기반 계산.
  DateTime _dayToDate(int year, int day) {
    return DateTime(year, 1, 1).add(Duration(days: day - 1));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('메모 모아보기')),
      body: _notes.isEmpty
          ? const _EmptyState()
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _notes.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, idx) {
                final n = _notes[idx];
                final date = _dayToDate(n.year, n.day);
                return _NoteTile(
                  note: n,
                  date: date,
                  onTap: () => _openDay(n),
                );
              },
            ),
    );
  }
}

class _NoteTile extends StatelessWidget {
  const _NoteTile({
    required this.note,
    required this.date,
    required this.onTap,
  });

  final Note note;
  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '${date.month}월 ${date.day}일',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(width: 8),
                Text(
                  note.referenceDisplay(),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              note.body,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Text(
          '아직 작성된 메모가 없어요.\n홈·캘린더에서 reading 옆 메모 버튼으로 기록할 수 있어요.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.black54),
        ),
      ),
    );
  }
}
