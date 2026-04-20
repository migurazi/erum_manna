import 'package:flutter/material.dart';
import '../app.dart';
import '../models/note.dart';
import '../services/note_service.dart';
import 'day_detail_screen.dart';

/// 메모 모아보기 — 기획서-3 §3-4.
class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  NoteService? _subscribed;
  List<Note> _notes = const [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final svc = MannaServices.of(context).noteService;
    if (_subscribed != svc) {
      _subscribed?.removeListener(_onNotesChanged);
      svc.addListener(_onNotesChanged);
      _subscribed = svc;
    }
    _reload();
  }

  @override
  void dispose() {
    _subscribed?.removeListener(_onNotesChanged);
    super.dispose();
  }

  void _onNotesChanged() {
    if (!mounted) return;
    setState(_reload);
  }

  /// TODO: 연도 드롭다운·좌우 화살표로 이전 연도 탐색 추가.
  void _reload() {
    final year = DateTime.now().year;
    _notes = _subscribed?.listByYear(year) ?? const [];
  }

  Future<void> _openDay(Note n) async {
    final date = _dayToDate(n.year, n.day);
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => DayDetailScreen(date: date),
    ));
  }

  /// day_of_year → DateTime. overflow 자동 처리로 366 이 다음 해로 밀리지 않게 add 기반.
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
            Text(note.body, maxLines: 3, overflow: TextOverflow.ellipsis),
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
