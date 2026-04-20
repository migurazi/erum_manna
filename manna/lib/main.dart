import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'services/schedule_service.dart';

void main() {
  // ScheduleService 는 앱 수명 주기 동안 단 1회 생성되어야 함
  // (C-1: build() 안 생성은 rebuild 때 마다 에셋 재파싱 위험).
  final scheduleService = ScheduleService();
  runApp(MannaApp(scheduleService: scheduleService));
}

class MannaApp extends StatelessWidget {
  const MannaApp({super.key, required this.scheduleService});

  final ScheduleService scheduleService;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '만나',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF8B6914)),
        useMaterial3: true,
      ),
      home: HomeScreen(scheduleService: scheduleService),
    );
  }
}
