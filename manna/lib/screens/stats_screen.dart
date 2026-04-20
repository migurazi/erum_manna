import 'dart:math' as math;
import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/material.dart';
import '../models/book_meta.dart';
import '../services/progress_service.dart';
import '../services/schedule_service.dart';
import '../services/stats_service.dart';

/// 통계 화면 — 기획서-3 §3-3.
///
/// StatsService.computeAll() 으로 **1회만** 통계 계산 후 스냅샷 기반 렌더링 (C-1).
class StatsScreen extends StatefulWidget {
  const StatsScreen({
    super.key,
    required this.scheduleService,
    required this.progressService,
  });

  final ScheduleService scheduleService;
  final ProgressService progressService;

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  late final Future<void> _loadFuture;

  @override
  void initState() {
    super.initState();
    // 이미 로드된 경우 동기 fast-path (M-4).
    _loadFuture = widget.scheduleService.isLoaded
        ? SynchronousFuture<void>(null)
        : widget.scheduleService.load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('통계')),
      body: FutureBuilder<void>(
        future: _loadFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final now = DateTime.now();
          final stats = StatsService(
            scheduleService: widget.scheduleService,
            progressService: widget.progressService,
          );
          // 1회만 계산 (C-1).
          final snap = stats.computeAll(now.year, now);
          return _StatsBody(snap: snap, now: now);
        },
      ),
    );
  }
}

class _StatsBody extends StatelessWidget {
  const _StatsBody({required this.snap, required this.now});

  final StatsSnapshot snap;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text('${snap.year}년', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        _YearlyProgress(
          progress: snap.yearlyProgressRate,
          chaptersRead: snap.totalChaptersRead,
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: _StatTile(
                label: '연속 읽기',
                value: '${snap.currentStreak}일',
                icon: Icons.local_fire_department,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatTile(
                label: '${now.month}월 완료율',
                value:
                    '${(snap.monthlyCompletionRate * 100).toStringAsFixed(0)}%',
                icon: Icons.calendar_today,
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Text(
          '완독한 책 (${snap.completedBooks.length}권)',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (snap.completedBooks.isEmpty)
          const Text(
            '아직 완독한 책이 없어요.',
            style: TextStyle(color: Colors.black54),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: snap.completedBooks
                .map((b) => Chip(
                      avatar: const Icon(Icons.menu_book, size: 16),
                      label: Text(b),
                    ))
                .toList(growable: false),
          ),
      ],
    );
  }
}

class _YearlyProgress extends StatelessWidget {
  const _YearlyProgress({required this.progress, required this.chaptersRead});

  final double progress;
  final int chaptersRead;

  @override
  Widget build(BuildContext context) {
    final percent = (progress * 100).toStringAsFixed(1);
    // value=0 일 때 진행 호가 전혀 안 보여 위젯이 고장 난 것처럼 보이는 문제
    // 회피 — 최소 0.005 을 부여 (L-5).
    final visibleValue = math.max(progress, 0.005);
    return Row(
      children: [
        SizedBox(
          width: 96,
          height: 96,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: visibleValue,
                  strokeWidth: 10,
                  backgroundColor: Colors.black12,
                ),
              ),
              Text(
                '$percent%',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '연간 통독 진도',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 4),
              // M-1: 1189 리터럴 대신 BookMeta 참조.
              Text(
                '$chaptersRead / ${BookMeta.totalBibleChapters}장',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.black12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: Colors.black54),
              const SizedBox(width: 6),
              Text(label, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 8),
          Text(value, style: Theme.of(context).textTheme.titleLarge),
        ],
      ),
    );
  }
}
