import 'package:bench_mvp_app/screens/home/season_tab.dart';
import 'package:bench_mvp_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'flow_test.dart' show career, json, setup;

final call = {
  'key': 'ASIANGAMES-2026', 'name': '2026 아시안게임 농구', 'host': '일본 아이치·나고야', 'dates': '2026년 9월 19일~10월 4일',
  'role': '로테이션', 'decision': 'PENDING', 'countryCode': 'KR', 'countryName': '대한민국',
};

Map<String, dynamic> prepare(Map<String, dynamic>? nationalCall) => {
      'lastSeason': null,
      'nextSeason': {'seasonLabel': '2026', 'stageLabel': '고3', 'team': {'name': '용산고등학교'}, 'position': 'C', 'buttonLabel': '고3 시즌 보내기'},
      'pro': null,
      'seasons': [],
      'nationalCall': nationalCall,
      'nationalSchedule': [
        {'key': 'ASIANGAMES-2026', 'name': '2026 아시안게임 농구', 'host': '일본 아이치·나고야', 'dates': null},
      ],
    };

void main() {
  testWidgets('대표팀: 일정 카드, 시즌 보내기 → 발탁 화면 → 합류 → 결정 요청 뒤 시즌 진행', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final (api, log, bodies) = await setup(tester, {
      'GET /api/career': (_) => json(200, career('ready')),
      'GET /api/career/season/prepare': (_) => json(200, prepare(call)),
      'POST /api/career/national/decision': (_) => json(200, {...call, 'decision': 'JOINED'}),
      'POST /api/career/season/advance': (_) => json(409, {'code': 'STATE_INVALID', 'message': 'x', 'fieldErrors': {}}),
    });
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Scaffold(body: SeasonTab(api: api, onRestart: () {})),
    ));
    await tester.pumpAndSettle();
    expect(find.text('국가대표 일정'), findsOneWidget);
    expect(find.text('일본 아이치·나고야 · 세부 일정 미정'), findsOneWidget);
    expect(find.textContaining('대표팀에 뽑혔어요'), findsOneWidget);

    await tester.tap(find.text('고3 시즌 보내기'));
    await tester.pumpAndSettle();
    expect(find.textContaining('대표팀에 발탁됐어요', findRichText: true), findsOneWidget);
    expect(find.text('KR'), findsOneWidget);
    await tester.tap(find.text('대표팀 합류'));
    await tester.pumpAndSettle();
    expect(bodies.first, '{"join":true}');
    expect(log.indexOf('POST /api/career/national/decision') < log.indexOf('POST /api/career/season/advance'), isTrue);
  });

  testWidgets('대표팀: 발탁 화면을 닫으면 결정도 시즌 진행도 하지 않는다', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final (api, log, _) = await setup(tester, {
      'GET /api/career': (_) => json(200, career('ready')),
      'GET /api/career/season/prepare': (_) => json(200, prepare(call)),
    });
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Scaffold(body: SeasonTab(api: api, onRestart: () {})),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('고3 시즌 보내기'));
    await tester.pumpAndSettle();
    tester.state<NavigatorState>(find.byType(Navigator).last).pop(); // 안드로이드 뒤로 가기
    await tester.pumpAndSettle();
    expect(log.where((l) => l.startsWith('POST')), isEmpty);
    expect(find.text('고3 시즌 보내기'), findsOneWidget);
  });
}
