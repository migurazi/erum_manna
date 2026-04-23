import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

/// 사용자 설정 서비스 — 폰트 배율 등.
///
/// 저장소: Hive box `settings` (단일 박스). shared_preferences 대신 Hive 를
/// 재사용해 path_provider 의존 회피.
///
/// ChangeNotifier — MannaApp.builder 가 구독하여 MediaQuery.textScaler 를
/// 실시간 반영.
class SettingsService extends ChangeNotifier {
  static const String defaultBoxName = 'settings';
  static const String _fontScaleKey = 'font_scale';

  /// 기본 배율 = 1.0 (기본 크기).
  static const double defaultFontScale = 1.0;

  /// 허용 배율 단계 — 노안 대비로 1.5 까지 확장.
  static const List<FontScaleOption> scaleOptions = [
    FontScaleOption('작게', 0.9),
    FontScaleOption('기본', 1.0),
    FontScaleOption('크게', 1.2),
    FontScaleOption('매우 크게', 1.5),
  ];

  final String _boxName;
  Box? _box;
  double _fontScale = defaultFontScale;

  SettingsService({String boxName = defaultBoxName}) : _boxName = boxName;

  Future<void> load() async {
    if (_box != null) return;
    _box = await Hive.openBox(_boxName);
    final stored = _box!.get(_fontScaleKey);
    if (stored is double) {
      _fontScale = _clamp(stored);
    } else if (stored is num) {
      _fontScale = _clamp(stored.toDouble());
    }
  }

  double get fontScale => _fontScale;

  /// 배율 설정. 허용 범위(0.5~2.0) 로 clamp 후 저장 + 통지.
  Future<void> setFontScale(double value) async {
    final clamped = _clamp(value);
    if (clamped == _fontScale) return;
    _fontScale = clamped;
    await _box?.put(_fontScaleKey, clamped);
    notifyListeners();
  }

  double _clamp(double v) => v.clamp(0.5, 2.0);
}

class FontScaleOption {
  final String label;
  final double scale;
  const FontScaleOption(this.label, this.scale);
}
