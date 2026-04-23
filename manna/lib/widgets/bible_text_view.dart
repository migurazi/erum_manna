import 'package:flutter/material.dart';
import '../models/reading.dart';
import '../services/bible_text_service.dart';

/// 단일 Reading 의 본문을 렌더링 (필요 시 여러 장 연속).
///
/// 절 번호는 본문에 작게 덧붙이고, 장 사이에는 장 구분 헤더를 넣는다.
/// Reading 이 절 범위(시 119 분할)면 해당 절만, 아니면 장 전체.
class BibleTextView extends StatelessWidget {
  const BibleTextView({
    super.key,
    required this.reading,
    required this.bibleTextService,
  });

  final Reading reading;
  final BibleTextService bibleTextService;

  @override
  Widget build(BuildContext context) {
    if (!bibleTextService.supports(reading.book)) {
      return _missingNotice('본문 데이터에 "${reading.book}" 이 없습니다.');
    }
    final chapters = reading.hasVerseRange
        ? bibleTextService.verseRange(
            reading.book,
            reading.chapterStart,
            reading.verseStart!,
            reading.verseEnd!,
          )
        : bibleTextService.chapterRange(
            reading.book,
            reading.chapterStart,
            reading.chapterEnd,
          );

    if (chapters.isEmpty) {
      return _missingNotice('본문을 찾을 수 없습니다.');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < chapters.length; i++) ...[
          if (i > 0) const SizedBox(height: 16),
          _ChapterBlock(
            chapter: chapters[i],
            hasVerseRange: reading.hasVerseRange,
            book: reading.book,
          ),
        ],
      ],
    );
  }

  Widget _missingNotice(String msg) => Builder(
        builder: (context) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            msg,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: Colors.black54),
          ),
        ),
      );
}

class _ChapterBlock extends StatelessWidget {
  const _ChapterBlock({
    required this.chapter,
    required this.hasVerseRange,
    required this.book,
  });

  final BibleChapter chapter;
  final bool hasVerseRange;
  final String book;

  /// 시편은 "편", 그 외 모든 책은 "장" (L-2).
  String get _unit => book == '시편' ? '편' : '장';

  @override
  Widget build(BuildContext context) {
    final header = hasVerseRange
        ? '${chapter.book} ${chapter.chapter}$_unit '
            '${chapter.verses.first.verse}-${chapter.verses.last.verse}절'
        : '${chapter.book} ${chapter.chapter}$_unit';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          header,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Colors.black54,
              ),
        ),
        const SizedBox(height: 4),
        Builder(builder: (context) {
          final bodyStyle =
              Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.55);
          final verseNumStyle = Theme.of(context)
              .textTheme
              .labelSmall
              ?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade600);
          return SelectableText.rich(
            TextSpan(
              children: [
                for (final v in chapter.verses) ...[
                  TextSpan(text: '${v.verse} ', style: verseNumStyle),
                  TextSpan(text: '${v.text} ', style: bodyStyle),
                ],
              ],
            ),
          );
        }),
      ],
    );
  }
}
