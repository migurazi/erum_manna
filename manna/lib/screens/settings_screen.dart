import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app.dart';
import '../services/settings_service.dart';

/// 설정 화면 — 기획서-3 §3-7. MVP: 데이터 초기화 + 앱 정보.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final int _currentYear = DateTime.now().year;

  int get _progressCountThisYear =>
      MannaServices.of(context)
          .progressService
          .allEntriesForYear(_currentYear)
          .length;

  int get _noteCountThisYear =>
      MannaServices.of(context).noteService.listByYear(_currentYear).length;

  Future<void> _resetCurrentYear() async {
    final services = MannaServices.of(context);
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
      await services.progressService.clearYear(_currentYear);
      progressCleared = true;
      await services.noteService.clearYear(_currentYear);
      if (!mounted) return;
      setState(() {});
      _showSnack(
        '$_currentYear년 데이터를 초기화했습니다.',
        duration: const Duration(seconds: 4),
      );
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

  void _showSnack(String msg, {Duration duration = const Duration(seconds: 2)}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: duration),
    );
  }

  /// 외부 브라우저로 URL 열기. 실패 시 스낵바.
  Future<void> _openUrl(String url) async {
    try {
      final ok = await launchUrl(Uri.parse(url),
          mode: LaunchMode.externalApplication);
      if (!ok && mounted) _showSnack('링크를 열 수 없어요.');
    } catch (_) {
      if (mounted) _showSnack('링크를 열 수 없어요.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('설정')),
      body: ListView(
        children: [
          const _SectionHeader('데이터'),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: Text('$_currentYear년 기록 초기화'),
            subtitle: Text(
              '체크 $_progressCountThisYear건 · 메모 $_noteCountThisYear건',
            ),
            onTap: _resetCurrentYear,
          ),

          const _SectionHeader('화면'),
          _FontScaleSection(
            settingsService: MannaServices.of(context).settingsService,
          ),

          // 디버그 빌드 전용 — 아직 구현 전인 항목들.
          if (!kReleaseMode) ...[
            const _SectionHeader('향후 추가 예정 (개발용)'),
            const _DisabledTile(
              icon: Icons.notifications_outlined,
              label: '알림 시간',
              subtitle: '준비 중',
            ),
            const _DisabledTile(
              icon: Icons.dark_mode_outlined,
              label: '다크 모드',
              subtitle: '준비 중',
            ),
            const _DisabledTile(
              icon: Icons.translate,
              label: '성경 번역 선택',
              subtitle: '준비 중',
            ),
          ],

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
          ListTile(
            leading: const Icon(Icons.church),
            title: const Text('이룸교회'),
            subtitle: const Text('erum.cc'),
            trailing: const Icon(Icons.open_in_new, size: 16),
            onTap: () => _openUrl('https://erum.cc/'),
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

/// 폰트 크기 선택 — RadioListTile 4단계.
/// SettingsService 리스너 — 변경 시 setState 로 라디오 체크 상태 반영.
class _FontScaleSection extends StatefulWidget {
  const _FontScaleSection({required this.settingsService});
  final SettingsService settingsService;

  @override
  State<_FontScaleSection> createState() => _FontScaleSectionState();
}

class _FontScaleSectionState extends State<_FontScaleSection> {
  @override
  void initState() {
    super.initState();
    widget.settingsService.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.settingsService.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.settingsService.fontScale;
    // Flutter 3.32+ 는 RadioGroup 이 상위에서 value/onChanged 를 관리.
    return RadioGroup<double>(
      groupValue: current,
      onChanged: (v) {
        if (v != null) widget.settingsService.setFontScale(v);
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final option in SettingsService.scaleOptions)
            RadioListTile<double>(
              title: Text(
                option.label,
                style: TextStyle(fontSize: 15 * option.scale),
              ),
              subtitle: Text('배율 ${option.scale}x'),
              value: option.scale,
              dense: true,
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Text(
              '앱 전체 글자 크기에 적용됩니다.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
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
    final disabled = Theme.of(context).disabledColor;
    return ListTile(
      leading: Icon(icon, color: disabled),
      title: Text(label, style: TextStyle(color: disabled)),
      subtitle: Text(subtitle, style: TextStyle(color: disabled)),
      enabled: false,
    );
  }
}
