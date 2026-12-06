import 'package:bench_mvp_app/screens/home/standings.dart';
import 'package:bench_mvp_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'flow_test.dart' show json, setup;

/// 번들 B: 홈 리그 순위 카드 → 전체 순위 화면.
void main() {
  Map<String, dynamic> table() => {
        'seasonNo': 2, 'seasonLabel': '2027', 'competitionName': '고교 농구 리그 · 전반기', 'teamCount': 6, 'games': 14,
        'myRank': 5, 'playoffTeams': 0,
        'rows': [
          for (var i = 1; i <= 6; i++)
            {'rank': i, 'teamId': 't$i', 'teamName': i == 5 ? '용산고등학교' : '상대$i', 'logoUrl': null,
              'wins': 14 - i * 2, 'losses': i * 2, 'mine': i == 5},
        ],
      };

  testWidgets('홈 카드: 위 3팀 + 우리 팀, 전체 순위에서 6팀 모두와 가상 기록 안내', (tester) async {
    String? query;
    final (api, _, _) = await setup(tester, {
      'GET /api/career/standings': (req) {
        query = req.url.query;
        return json(200, table());
      },
    });
    await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: Scaffold(body: StandingsCard(api: api))));
    await tester.pumpAndSettle();
    expect(find.text('리그 순위'), findsOneWidget);
    expect(find.text('상대1'), findsOneWidget);
    expect(find.text('상대3'), findsOneWidget);
    expect(find.text('상대4'), findsNothing);
    expect(find.text('용산고등학교 (우리 팀)'), findsOneWidget);
    expect(find.text('⋯'), findsOneWidget);
    await tester.tap(find.text('전체 순위'));
    await tester.pumpAndSettle();
    expect(query, 'seasonNo=2');
    expect(find.text('상대6'), findsOneWidget);
    expect(find.text('4승 10패'), findsOneWidget); // 5위 우리 팀
    expect(find.textContaining('가상 기록'), findsOneWidget);
  });

  testWidgets('순위가 없으면(404) 카드를 숨긴다', (tester) async {
    final (api, _, _) = await setup(tester, {
      'GET /api/career/standings': (_) => json(404, {'code': 'NO_STANDINGS', 'message': 'x', 'fieldErrors': {}}),
    });
    await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: Scaffold(body: StandingsCard(api: api))));
    await tester.pumpAndSettle();
    expect(find.text('리그 순위'), findsNothing);
  });
}
