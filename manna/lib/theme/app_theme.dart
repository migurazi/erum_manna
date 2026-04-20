import 'package:flutter/material.dart';

/// 만나 앱 테마 — 기획서-3 §5 "디자인 시스템".
///
/// 컬러 팔레트:
/// - 크림 아이보리 배경 + 흰 Surface 대비로 "양피지" 느낌
/// - 골드(#8B6914) 포인트 — 제목·체크 완료·Chip 악센트
/// - 본문은 진한 브라운(#3B2F1E) 로 가독성 확보
///
/// Material 3 기반. ColorScheme.fromSeed 대신 수동 지정으로 브랜드 색 고정.
class AppColors {
  AppColors._();

  static const Color primary = Color(0xFF8B6914); // 따뜻한 골드
  static const Color accent = Color(0xFFC9A84C); // 밝은 골드
  static const Color background = Color(0xFFFBF7F0); // 아이보리 크림
  static const Color surface = Color(0xFFFFFFFF); // 카드·Dialog
  static const Color text = Color(0xFF3B2F1E); // 짙은 브라운
  static const Color textSub = Color(0xFF6B6B6B);
  static const Color success = Color(0xFF5A8A5A); // 체크 완료
  static const Color bonusDay = Color(0xFFD4B98C); // Cascade 보너스
  static const Color preview = Color(0xFFB0B0B0); // 미리 읽음

  /// 배경 텍스처용 — 골드 톤, 너무 투명하면 안 보여 12% 내외로.
  static Color get textureDot => primary.withAlpha(30); // ~12%
}

class AppTheme {
  AppTheme._();

  static ThemeData light() {
    final base = ThemeData.light(useMaterial3: true);
    final colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.primary,
      onPrimary: Colors.white,
      secondary: AppColors.accent,
      onSecondary: AppColors.text,
      surface: AppColors.surface,
      onSurface: AppColors.text,
      surfaceContainerHighest: const Color(0xFFF5EFE0),
      error: Colors.redAccent,
      onError: Colors.white,
    );

    return base.copyWith(
      colorScheme: colorScheme,
      // Scaffold 자체는 투명 — 전역 AppBackground (MaterialApp.builder) 가 그리는
      // 크림 그라데이션 + 점 텍스처가 모든 화면에서 같이 보이도록.
      scaffoldBackgroundColor: Colors.transparent,
      // 본문 가독성 위주 — 세리프로 강조하되 밀도 작은 곳은 sans.
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.text,
        displayColor: AppColors.text,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.text,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0xFFE8E0CC),
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: Color(0xFFE8E0CC)),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.primary;
          }
          return null;
        }),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
