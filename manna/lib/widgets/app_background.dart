import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// 화면 배경 래퍼 — 크림 베이스 + 세로 그라데이션 + 은은한 골드 점 텍스처.
///
/// "양피지"/종이 느낌을 주어 밋밋함을 완화하되 본문 가독성은 유지.
/// 텍스처는 procedural (에셋 이미지 불필요).
///
/// 사용 예:
/// ```dart
/// Scaffold(
///   body: const AppBackground(child: MyContent()),
/// )
/// ```
class AppBackground extends StatelessWidget {
  const AppBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        // 상단 살짝 밝은 크림, 하단 살짝 다크 아이보리 — 세로 그라데이션.
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFFDF9F0),
            AppColors.background,
            Color(0xFFF5EFE0),
          ],
          stops: [0.0, 0.4, 1.0],
        ),
      ),
      child: CustomPaint(
        painter: const _PaperTexturePainter(),
        child: child,
      ),
    );
  }
}

/// 고정 시드 기반의 procedural 점 텍스처.
/// 매 빌드마다 동일한 패턴 생성 → 시각 플리커 없음.
class _PaperTexturePainter extends CustomPainter {
  const _PaperTexturePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(42); // 고정 시드
    final paint = Paint()..color = AppColors.textureDot;
    // 면적당 약 0.3 point/100px². 화면에 따라 비례.
    final count = (size.width * size.height / 4000).clamp(40, 600).toInt();
    for (int i = 0; i < count; i++) {
      final x = rnd.nextDouble() * size.width;
      final y = rnd.nextDouble() * size.height;
      final r = 0.5 + rnd.nextDouble() * 1.0; // 0.5~1.5px
      canvas.drawCircle(Offset(x, y), r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _PaperTexturePainter oldDelegate) => false;
}
