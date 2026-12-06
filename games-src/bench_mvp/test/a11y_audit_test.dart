// 6장 확인: 터치 영역 48×48(androidTapTargetGuideline)과 글자 대비(textContrastGuideline)를 화면별로 잰다.
// 결과는 기록용으로 출력하고, 시험 자체는 측정이 끝나면 통과한다(실패 항목은 docs/design-to-flutter.md에 남긴다).
import 'package:bench_mvp_app/screens/home/pro_contract_card.dart';
import 'package:bench_mvp_app/screens/home/reaction_tab.dart';
import 'package:bench_mvp_app/screens/home/record_tab.dart';
import 'package:bench_mvp_app/screens/home/season_tab.dart';
import 'package:bench_mvp_app/screens/landing_screen.dart';
import 'package:bench_mvp_app/screens/ranking_screen.dart';
import 'package:bench_mvp_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'flow_test.dart' show career, json, setup;
import 'national_test.dart' as nat;
import 'pro_tab_test.dart' as pro;
import 'ranking_test.dart' as rk;
import 'records_reactions_test.dart' as rr;

Future<void> audit(WidgetTester tester, String name, Widget screen) async {
  for (final b in Brightness.values) {
    await _audit(tester, "$name(${b == Brightness.dark ? "다크" : "라이트"})", screen, b);
  }
}

Future<void> _audit(WidgetTester tester, String name, Widget screen, Brightness brightness) async {
  final handle = tester.ensureSemantics();
  await tester.pumpWidget(MaterialApp(theme: buildTheme(brightness), home: screen));
  await tester.pumpAndSettle();
  final tap = await androidTapTargetGuideline.evaluate(tester);
  final contrast = await textContrastGuideline.evaluate(tester);
  String short(String r) => r.split('\n').where((l) => l.trim().isNotEmpty).take(6).join(' | ');
  // ignore: avoid_print
  print('A11Y $name | 터치48 ${tap.passed ? '통과' : '미달'} | 대비 ${contrast.passed ? '통과' : '미달'}'
      '${tap.passed ? '' : '\n  터치: ${short(tap.reason ?? '')}'}${contrast.passed ? '' : '\n  대비: ${short(contrast.reason ?? '')}'}');
  handle.dispose();
}

void main() {
  setUp(() {});
  testWidgets('접근성 측정: 랜딩', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final (api, _, _) = await setup(tester, {'GET /api/rankings/today-top': (_) => json(200, [])});
    await audit(tester, '랜딩', LandingScreen(api: api));
  });

  testWidgets('접근성 측정: 시즌 탭(대표팀 일정·계약 카드)', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final (api, _, _) = await setup(tester, {
      'GET /api/career': (_) => json(200, career('ready')),
      'GET /api/career/season/prepare': (_) => json(200, {...nat.prepare(nat.call), 'pro': pro.pro()}),
    });
    await audit(tester, '시즌 탭', Scaffold(body: SeasonTab(api: api, onRestart: () {})));
  });

  testWidgets('접근성 측정: 계약 카드 단독', (tester) async {
    final (api, _, _) = await setup(tester, {});
    await audit(tester, '계약 카드', Scaffold(body: SingleChildScrollView(child: ProContractCard(api: api, pro: pro.pro(), onChanged: () {}))));
  });

  testWidgets('접근성 측정: 반응 탭', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final (api, _, _) = await setup(tester, {
      'GET /api/career/reactions': (_) => json(200, {'seasons': [{'seasonNo': 1, 'seasonLabel': '2026 시즌'}], 'seasonNo': 1, 'stories': [rr.story('기사', 1)]}),
    });
    await audit(tester, '반응 탭', Scaffold(body: ReactionTab(api: api)));
  });

  testWidgets('접근성 측정: 기록 탭', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await setup(tester, {});
    await audit(tester, '기록 탭', const Scaffold(body: RecordBody(data: {
      'trophyCount': 0, 'awardCount': 0, 'trophies': [], 'awards': [], 'rows': [],
    })));
  });

  testWidgets('접근성 측정: 랭킹', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final (api, _, _) = await setup(tester, {'GET /api/rankings': (_) => json(200, rk.board('all'))});
    await audit(tester, '랭킹', RankingScreen(api: api));
  });
}
