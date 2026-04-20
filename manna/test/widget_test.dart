// MannaApp smoke test. 홈 화면이 에러 없이 빌드되는지만 확인.
// rootBundle 은 테스트 환경에서 동작하지 않을 수 있어 주입된 ScheduleService 가
// load() 에 실패할 수 있지만 smoke 단계에선 AppBar 렌더링만 검증.

import 'package:flutter_test/flutter_test.dart';

import 'package:manna/main.dart';
import 'package:manna/services/schedule_service.dart';

void main() {
  testWidgets('MannaApp renders app bar with title', (tester) async {
    final svc = ScheduleService();
    await tester.pumpWidget(MannaApp(scheduleService: svc));

    expect(find.text('만나'), findsOneWidget);
  });
}
