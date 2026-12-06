import 'package:bench_mvp_app/screens/info/info_screens.dart';
import 'package:bench_mvp_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'flow_test.dart' show json, setup;

void main() {
  testWidgets('의견 보내기: 공지 첫 줄 → 두 질문 다 골라야 보내기 활성 → POST → 토스트, 하루 한도는 안내', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    var limit = false;
    final (api, log, bodies) = await setup(tester, {
      'GET /api/notices': (_) => json(200, []),
      'POST /api/feedback': (_) => limit
          ? json(409, {'code': 'FEEDBACK_LIMIT', 'message': 'x', 'fieldErrors': {}})
          : json(201, {'id': 1, 'q1': 'GREAT', 'q2': 'BUGS', 'createdAt': 'x'}),
    });
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Scaffold(body: TopActions(api: api, active: true, onRestart: () {})),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('공지'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('NEW · 의견 보내기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('보내기'));
    await tester.pumpAndSettle();
    expect(log.where((l) => l.startsWith('POST')), isEmpty); // 비활성
    await tester.tap(find.text('아주 재미있어요'));
    await tester.tap(find.text('버그 수정'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('보내기'));
    await tester.pumpAndSettle();
    expect(bodies.last, '{"q1":"GREAT","q2":"BUGS"}');
    expect(find.text('의견을 보냈어요. 고마워요!'), findsOneWidget);

    limit = true;
    await tester.tap(find.text('NEW · 의견 보내기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('보통이에요'));
    await tester.tap(find.text('화면과 연출'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('보내기'));
    await tester.pumpAndSettle();
    expect(find.text('의견은 하루에 3번까지 보낼 수 있어요'), findsOneWidget);
    expect(find.text('설문'), findsOneWidget); // 실패하면 시트에 머문다
  });
}
