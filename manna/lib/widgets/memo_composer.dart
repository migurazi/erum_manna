import 'package:flutter/material.dart';
import '../models/note.dart';

/// 메모 작성·수정 다이얼로그.
///
/// 신규 작성 시 [existing] = null. 수정 시 [existing] 전달.
/// 반환값: `MemoComposerResult` — 저장/삭제/취소 여부 + 본문.
///
/// 삭제는 수정 모드에서만 가능.
class MemoComposer extends StatefulWidget {
  const MemoComposer({super.key, this.existing, required this.referenceLabel});

  final Note? existing;

  /// 다이얼로그 상단에 표시할 본문 범위 (예: "사무엘하 6-8장").
  final String referenceLabel;

  @override
  State<MemoComposer> createState() => _MemoComposerState();
}

class _MemoComposerState extends State<MemoComposer> {
  late final TextEditingController _ctrl;

  /// 저장 버튼 활성화 상태. body 가 비어 있으면 저장 불가 (C-1).
  bool _canSave = false;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.existing?.body ?? '');
    _canSave = _ctrl.text.trim().isNotEmpty;
    _ctrl.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _ctrl.removeListener(_onTextChanged);
    _ctrl.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    final enabled = _ctrl.text.trim().isNotEmpty;
    if (enabled != _canSave) {
      setState(() {
        _canSave = enabled;
      });
    }
  }

  void _save() {
    if (!_canSave) return;
    Navigator.of(context).pop(
      MemoComposerResult.save(_ctrl.text),
    );
  }

  void _delete() {
    Navigator.of(context).pop(MemoComposerResult.delete());
  }

  void _cancel() {
    Navigator.of(context).pop(MemoComposerResult.cancel());
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return AlertDialog(
      title: Text(isEdit ? '메모 수정' : '메모 작성'),
      // 다이얼로그 폭 — 데스크톱/웹 에서는 충분히 넓게, 모바일에서는 화면폭의 90%
      // 로 자동 축소 (560 고정 시 360dp 폰에서 overflow 위험 M-2).
      content: SizedBox(
        width: MediaQuery.of(context).size.width < 620
            ? MediaQuery.of(context).size.width * 0.9
            : 560,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.referenceLabel,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _ctrl,
              minLines: 10,
              maxLines: 20,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: '말씀을 읽고 느낀 점을 기록해 보세요.',
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
              textAlignVertical: TextAlignVertical.top,
            ),
          ],
        ),
      ),
      actions: [
        if (isEdit)
          TextButton(
            onPressed: _delete,
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('삭제'),
          ),
        TextButton(onPressed: _cancel, child: const Text('취소')),
        FilledButton(
          onPressed: _canSave ? _save : null,
          child: const Text('저장'),
        ),
      ],
    );
  }
}

/// 다이얼로그 결과 타입.
class MemoComposerResult {
  final MemoAction action;
  final String body;

  const MemoComposerResult._(this.action, this.body);
  factory MemoComposerResult.save(String body) =>
      MemoComposerResult._(MemoAction.save, body);
  factory MemoComposerResult.delete() =>
      const MemoComposerResult._(MemoAction.delete, '');
  factory MemoComposerResult.cancel() =>
      const MemoComposerResult._(MemoAction.cancel, '');

  bool get isSave => action == MemoAction.save;
  bool get isDelete => action == MemoAction.delete;
  bool get isCancel => action == MemoAction.cancel;
}

enum MemoAction { save, delete, cancel }
