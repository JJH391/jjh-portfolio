import 'package:bench_mvp_app/screens/home/pro_contract_card.dart';
import 'package:bench_mvp_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'flow_test.dart' show json, setup;

Map<String, dynamic> pro({bool raise = true, String? raiseResult, bool enlist = true, bool retired = false}) => {
      'league': 'KBL · 1부', 'contractYearsLeft': 2, 'wage': 30000000, 'role': 'ROTATION', 'military': '미필',
      'militaryStatus': 'PENDING', 'fame': 4, 'fameLabel': '무명', 'nationalRetired': retired,
      'raiseAvailable': raise, 'raiseResult': raiseResult, 'canEnlist': enlist,
    };

Future<void> pump(WidgetTester tester, Widget card) => tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Scaffold(body: SingleChildScrollView(child: card)),
    ));

void main() {
  testWidgets('프로 계약 카드: 명성 표시, 연봉 협상 요청 → 결과 토스트와 다시 불러오기', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final (api, log, _) = await setup(tester, {
      'POST /api/career/raise-request': (_) => json(200, {'result': 'REJECTED', 'resultText': '협상 거절: …'}),
    });
    var reloads = 0;
    await pump(tester, ProContractCard(api: api, pro: pro(), onChanged: () => reloads++));
    await tester.pumpAndSettle();
    expect(find.text('4 · 무명'), findsOneWidget);
    await tester.tap(find.text('연봉 인상 협상 요청'));
    await tester.pumpAndSettle();
    expect(log, contains('POST /api/career/raise-request'));
    expect(find.text('구단이 협상을 거절했어요'), findsOneWidget);
    expect(reloads, 1);
  });

  testWidgets('요청한 시즌에는 버튼 대신 결과 문구, 병역은 확인 시트에서 취소하면 요청 없음', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final (api, log, bodies) = await setup(tester, {
      'POST /api/career/military/apply': (_) => json(409, {'code': 'MILITARY_REJECTED', 'message': 'x', 'fieldErrors': {}}),
    });
    await pump(tester, ProContractCard(api: api, pro: pro(raise: false, raiseResult: '협상 성공: 연봉 3,000만 원 → 3,800만 원'), onChanged: () {}));
    await tester.pumpAndSettle();
    expect(find.text('연봉 인상 협상 요청'), findsNothing);
    expect(find.text('협상 성공: 연봉 3,000만 원 → 3,800만 원'), findsOneWidget);

    await tester.tap(find.text('상무 지원'));
    await tester.pumpAndSettle();
    expect(find.text('상무에 지원할까요?'), findsOneWidget);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(log, isEmpty);

    await tester.tap(find.text('상무 지원'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('지원하기'));
    await tester.pumpAndSettle();
    expect(bodies.single, '{"type":"SANGMU"}');
    expect(find.text('상무 선발 기준(27세 이하, 종합 능력치 55)에 맞지 않아요.'), findsOneWidget);
  });

  testWidgets('국가대표 은퇴 후에는 선언 버튼 대신 안내', (tester) async {
    final (api, _, _) = await setup(tester, {});
    await pump(tester, ProContractCard(api: api, pro: pro(retired: true, enlist: false), onChanged: () {}));
    await tester.pumpAndSettle();
    expect(find.text('국가대표 은퇴 선언'), findsNothing);
    expect(find.text('국가대표에서 은퇴했어요'), findsOneWidget);
    expect(find.text('상무 지원'), findsNothing);
  });
}
