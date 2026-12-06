import 'package:bench_mvp_app/screens/ranking_screen.dart';
import 'package:bench_mvp_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'flow_test.dart' show json, setup;

Map<String, dynamic> entry(int id, String pos, int rank, {bool mine = false}) => {
      'id': id, 'careerId': id, 'nickname': '선수$id', 'position': pos, 'nationality': 'KR', 'avatarId': 1, 'mvpCount': 2,
      'peakOvr': 88, 'awardCount': 5, 'careerPoints': 9000, 'seasons': 12, 'games': 700, 'trophyCount': 1, 'oneClub': false,
      'registeredAt': '2026-11-11T10:00', 'rank': rank, 'mine': mine,
    };

Map<String, dynamic> board(String filter) => {
      'date': '2026-11-11',
      'dates': [{'date': '2026-11-11', 'label': '오늘 11.11'}, {'date': '2026-11-10', 'label': '11.10'}],
      'aggregatedAt': '13:30', 'total': 2,
      'best5': [
        {'position': 'PG', 'entry': entry(1, 'PG', 1)}, {'position': 'SG', 'entry': null}, {'position': 'SF', 'entry': null},
        {'position': 'PF', 'entry': null}, {'position': 'C', 'entry': entry(2, 'C', 2, mine: true)},
      ],
      'top100': filter == 'center' ? [entry(2, 'C', 1, mine: true)] : [entry(1, 'PG', 1), entry(2, 'C', 2, mine: true)],
      'mine': [
        {'careerId': 2, 'nickname': '선수2', 'position': 'C', 'seasons': 12, 'peakOvr': 88, 'trophies': 1, 'registered': true,
          'statusText': '랭킹에 등록됐어요', 'retiredAt': '2026-11-11'},
        {'careerId': 9, 'nickname': '학생', 'position': 'SF', 'seasons': 2, 'peakOvr': 55, 'trophies': 0, 'registered': false,
          'statusText': '성인 무대 기록이 없어 랭킹 대상이 아니에요', 'retiredAt': '2026-11-11'},
      ],
    };

void main() {
  testWidgets('랭킹: 베스트 5 코트(빈 자리), 랭킹 100 필터, 나의 기록 → 불러오기 확인', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final (api, log, _) = await setup(tester, {
      'GET /api/rankings': (req) => json(200, board(req.url.queryParameters['filter'] ?? 'all')),
    });
    await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: RankingScreen(api: api)));
    await tester.pumpAndSettle();
    expect(find.text('13:30 집계'), findsOneWidget);
    expect(find.text('비어 있음'), findsNWidgets(3));
    expect(find.text('나의 기록 2'), findsOneWidget);

    await tester.tap(find.text('랭킹 100'));
    await tester.pumpAndSettle();
    expect(find.text('선수1'), findsOneWidget);
    await tester.tap(find.text('센터'));
    await tester.pumpAndSettle();
    expect(find.text('선수1'), findsNothing);
    expect(log.length, 2);

    await tester.tap(find.text('나의 기록 2'));
    await tester.pumpAndSettle();
    expect(find.text('성인 무대 기록이 없어 랭킹 대상이 아니에요'), findsOneWidget);
    await tester.tap(find.text('기록 보기 →').last);
    await tester.pumpAndSettle();
    expect(find.text('커리어를 불러올까요?'), findsOneWidget);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(find.text('커리어를 불러올까요?'), findsNothing);
  });
}
