import 'package:bench_mvp_app/screens/retirement_screen.dart';
import 'package:bench_mvp_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'flow_test.dart' show json, setup;

Map<String, dynamic> summary(int id) => {
      'careerId': id, 'nickname': '은퇴보강', 'position': 'C', 'jerseyNumber': 33, 'period': '2026–2036', 'seasons': 11,
      'retiredAge': 27, 'proTotals': {'games': 500, 'points': 5000, 'rebounds': 3000, 'assists': 400, 'avgRating': 6.7},
      'peakOvr': 78, 'peakOvrYear': 2033, 'funds': 0, 'totalEarnings': 1000000000, 'history': [],
      'trophies': ['KBL 플레이오프 우승 (2031)'], 'awards': ['KBL 리바운드왕 (2032)'],
      'similarPlayer': {
        'best': {'key': 'c_anchor', 'name': '백승민', 'title': '골밑의 수호신', 'text': '설명', 'country': 'KR', 'position': 'C', 'percent': 78},
        'sameCountry': [{'key': 'pf_banger', 'name': '임도현', 'title': '궂은일 전문가', 'text': '', 'country': 'KR', 'position': 'PF', 'percent': 72}],
        'myPerGame': [10.0, 6.0, 0.8],
      },
      'legend': {'teamId': 'kbl-x', 'teamName': '청주 이글스', 'seasons': 7, 'jerseyNumber': 33},
    };

void main() {
  testWidgets('은퇴: 처음 열면 스토리 5장 → 요약(레전드·닮은 선수·트로피), 다시 열어도 자동으로는 한 번만', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final (api, _, _) = await setup(tester, {'GET /api/career/retirement': (_) => json(200, summary(777))});
    await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: RetirementScreen(api: api)));
    await tester.pumpAndSettle();
    expect(find.text('은퇴보강 선수의 11년 농구 인생이 끝났어요'), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('다음'));
      await tester.pumpAndSettle();
    }
    expect(find.textContaining('백승민 · 골밑의 수호신'), findsOneWidget);
    await tester.tap(find.text('요약 보기'));
    await tester.pumpAndSettle();
    expect(find.text('청주 이글스 레전드'), findsOneWidget);
    expect(find.text('골밑의 수호신 · 78% 일치'), findsOneWidget);
    expect(find.text('트로피 1 · 개인상 1'), findsOneWidget);

    await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: RetirementScreen(api: api)));
    await tester.pumpAndSettle();
    expect(find.text('은퇴보강 선수의 11년 농구 인생이 끝났어요'), findsNothing);
    await tester.tap(find.text('커리어 요약 다시 보기'));
    await tester.pumpAndSettle();
    expect(find.text('은퇴보강 선수의 11년 농구 인생이 끝났어요'), findsOneWidget);
  });
}
