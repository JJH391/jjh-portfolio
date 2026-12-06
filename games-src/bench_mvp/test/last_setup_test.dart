import 'package:bench_mvp_app/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'flow_test.dart' show json, setup;

/// 지난 설정 불러오기(SPEC C2): 이름·등번호·포지션·주로 쓰는 손·국적·시작 국가·학교를 모두 채운다.
void main() {
  testWidgets('지난 설정 불러오기: 7칸을 모두 채운다(미국 시작 국가 학교 포함)', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final (api, log, _) = await setup(tester, {
      'GET /api/career': (_) => json(404, {'code': 'NO_CAREER', 'message': 'x', 'fieldErrors': {}}),
      'GET /api/career/retirement': (_) => json(404, {'code': 'NOT_FOUND', 'message': 'x', 'fieldErrors': {}}),
      'GET /api/rankings/today-top': (_) => json(200, []),
      'GET /api/schools': (req) => req.url.queryParameters['country'] == 'US'
          ? json(200, {'items': [
              {'id': 'us-oak-hill', 'name': '오크힐 아카데미', 'subtitle': '프렙', 'logoUrl': null},
              {'id': 'us-montverde', 'name': '몬트버드 아카데미', 'subtitle': '프렙', 'logoUrl': null},
            ]})
          : json(200, {'items': [
              {'id': 'kr-yongsan-hs', 'name': '용산고등학교', 'subtitle': '고교 · 서울', 'logoUrl': null},
              {'id': 'kr-samil-hs', 'name': '삼일상업고등학교', 'subtitle': '고교 · 수원', 'logoUrl': null},
            ]}),
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('setupLast',
        '{"nickname":"시연선수","jerseyNumber":23,"position":"SF","hand":"LEFT","nationality":"US","startCountry":"US","schoolId":"us-montverde","schoolName":"몬트버드 아카데미","styleName":"스코어링 포워드","avatarId":7}');
    await tester.pumpWidget(BenchMvpApp(api: api));
    await tester.pumpAndSettle();
    await tester.tap(find.text('새로운 인생 시작하기'));
    await tester.pumpAndSettle();
    // 아바타 단계가 첫 화면이면 넘어간다
    if (find.text('이 아바타로 할게요').evaluate().isNotEmpty) {
      await tester.tap(find.text('이 아바타로 할게요'));
      await tester.pumpAndSettle();
    }
    expect(find.text('지난 설정 불러오기'), findsOneWidget);
    await tester.tap(find.text('불러오기'));
    await tester.pumpAndSettle();

    final name = tester.widget<TextField>(find.widgetWithText(TextField, '이름')).controller!.text;
    final jersey = tester.widget<TextField>(find.widgetWithText(TextField, '등번호')).controller!.text;
    expect(name, '시연선수');
    expect(jersey, '23');
    expect(find.textContaining('SF'), findsWidgets);
    expect(find.text('왼손'), findsOneWidget);
    expect(find.textContaining('미국'), findsNWidgets(2)); // 국적·시작 국가
    expect(find.text('몬트버드 아카데미'), findsOneWidget);
    expect(log.where((l) => l == 'GET /api/schools'), isNotEmpty);
    expect(find.text('지난 설정을 불러왔어요'), findsOneWidget); // 눌렀다는 안내
    expect(find.text('다시 불러오기'), findsOneWidget);
    expect(find.textContaining('시연선수 · 스몰포워드'), findsOneWidget); // 요약은 스타일 대신 포지션
  });
}
