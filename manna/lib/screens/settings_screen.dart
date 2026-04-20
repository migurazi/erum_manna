import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/note_service.dart';
import '../services/progress_service.dart';

/// 설정 화면 — 기획서-3 §3-7.
///
/// MVP 범위: **데이터 초기화 + 앱 정보 + 저작권**.
/// 확장 예정 (Phase 2): 알림 시간 / 폰트 크기 / 다크모드 / 번역 선택 / Cascade 리셋.
/// 섹션 구조를 미리 만들어 두어 향후 추가가 간단하도록.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.progressService,
    required this.noteService,
  });

  final ProgressService progressService;
  final NoteService noteService;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final int _currentYear = DateTime.now().year;

  int get _progressCountThisYear =>
      widget.progressService.allEntriesForYear(_currentYear).length;

  int get _noteCountThisYear =>
      widget.noteService.listByYear(_currentYear).length;

  /// 올해 데이터 초기화 (체크 + 메모).
  ///
  /// **원자성 주의 (C-1)**: Hive 는 box 간 트랜잭션을 지원하지 않으므로
  /// 체크·메모 두 호출 중 하나만 성공할 수 있음. 실패 케이스는 catch 하여
  /// 사용자에게 "일부만 삭제됨" 을 고지.
  Future<void> _resetCurrentYear() async {
    final progress = _progressCountThisYear;
    final notes = _noteCountThisYear;
    if (progress == 0 && notes == 0) {
      _showSnack('올해 기록된 데이터가 없습니다.');
      return;
    }
    final confirmed = await _confirmDialog(
      title: '$_currentYear년 데이터 초기화',
      body: '체크 $progress건, 메모 $notes건을 모두 삭제합니다.\n이 작업은 되돌릴 수 없습니다.',
    );
    if (!confirmed || !mounted) return;

    bool progressCleared = false;
    try {
      await widget.progressService.clearYear(_currentYear);
      progressCleared = true;
      await widget.noteService.clearYear(_currentYear);
      if (!mounted) return;
      setState(() {});
      _showSnack('$_currentYear년 데이터를 초기화했습니다.');
    } catch (e) {
      debugPrint('reset error: $e');
      if (!mounted) return;
      setState(() {});
      final detail = progressCleared
          ? '체크 기록은 삭제되었지만 메모 삭제 중 문제가 발생했습니다.'
          : '초기화 중 문제가 발생했습니다. 앱을 재시작하고 다시 시도해 주세요.';
      _showSnack(detail);
    }
  }

  Future<bool> _confirmDialog({required String title, required String body}) async {
    // M-4: dialogContext 매개변수를 명시적으로 받아 캡처 관용구 준수.
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('취소'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
    );
  }

  /// 외부 브라우저로 URL 열기 — 웹에서는 새 탭, 모바일에서는 브라우저/앱.
  /// launch 실패 시 스낵바 안내.
  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) _showSnack('링크를 열 수 없어요.');
    } catch (e) {
      if (mounted) _showSnack('링크를 열 수 없어요.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('설정')),
      body: ListView(
        children: [
          const _SectionHeader('만나 묵상 리소스'),
          ListTile(
            leading: const Icon(Icons.play_circle_outline),
            title: const Text('유튜브 말씀묵상'),
            subtitle: const Text('이룸교회 만나 플레이리스트'),
            trailing: const Icon(Icons.open_in_new, size: 16),
            onTap: () => _openUrl(
              'https://www.youtube.com/playlist?list=PL8C0g-lx4lsF9_uBJg6uIso5N_-IYy-pb',
            ),
          ),
          ListTile(
            leading: const Icon(Icons.forum_outlined),
            title: const Text('만나 카페 말씀묵상'),
            subtitle: const Text('이룸교회 게시판'),
            trailing: const Icon(Icons.open_in_new, size: 16),
            onTap: () => _openUrl('http://erum.cc/board_cWKo74'),
          ),

          const _SectionHeader('데이터'),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: Text('$_currentYear년 기록 초기화'),
            subtitle: Text(
              '체크 $_progressCountThisYear건 · 메모 $_noteCountThisYear건',
            ),
            onTap: _resetCurrentYear,
          ),

          const _SectionHeader('향후 추가 예정'),
          const _DisabledTile(
            icon: Icons.notifications_outlined,
            label: '알림 시간',
            subtitle: 'Phase 2',
          ),
          const _DisabledTile(
            icon: Icons.text_fields,
            label: '폰트 크기',
            subtitle: 'Phase 2',
          ),
          const _DisabledTile(
            icon: Icons.dark_mode_outlined,
            label: '다크 모드',
            subtitle: 'Phase 2',
          ),
          const _DisabledTile(
            icon: Icons.translate,
            label: '성경 번역 선택',
            subtitle: '개역개정 허가 대기 중',
          ),

          const _SectionHeader('앱 정보'),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('이룸교회 만나'),
            subtitle: Text('성경통독 동반 앱'),
          ),
          const ListTile(
            leading: Icon(Icons.menu_book_outlined),
            title: Text('성경 본문'),
            subtitle: Text('개역한글판 1938 · 공개 도메인'),
          ),
          const ListTile(
            leading: Icon(Icons.church),
            title: Text('이룸교회'),
            subtitle: Text('erum.cc'),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.bold,
            ),
      ),
    );
  }
}

class _DisabledTile extends StatelessWidget {
  const _DisabledTile({
    required this.icon,
    required this.label,
    required this.subtitle,
  });

  final IconData icon;
  final String label;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    // M-3: 하드코딩 Colors.black* 대신 theme 색상 사용 — 다크모드 대응.
    final disabled = Theme.of(context).disabledColor;
    return ListTile(
      leading: Icon(icon, color: disabled),
      title: Text(label, style: TextStyle(color: disabled)),
      subtitle: Text(subtitle, style: TextStyle(color: disabled)),
      enabled: false,
    );
  }
}
