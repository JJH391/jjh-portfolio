import 'package:bench_mvp_app/screens/home/turning_point.dart';
import 'package:bench_mvp_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 전환점 그림 상자: 그림 파일이 하나도 없으면(사건·묶음·종류 모두 없음) 아이콘을 가운데에 그린다.
void main() {
  testWidgets('그림이 없으면 아이콘 대체', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: const Scaffold(
        body: SizedBox(
          width: 360,
          height: 180,
          child: TurningArt(eventKey: 'no_such_event', kind: 'injury', fallback: Center(child: Icon(Icons.healing_rounded))),
        ),
      ),
    ));
    // 에셋 로드 실패가 비동기로 오므로 실제 시간을 조금 흘린다
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.healing_rounded), findsOneWidget);
  });
}
