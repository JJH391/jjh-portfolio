import 'package:bench_mvp_app/screens/home/reaction_tab.dart';
import 'package:bench_mvp_app/screens/home/record_tab.dart';
import 'package:bench_mvp_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'flow_test.dart' show json, setup;

Map<String, dynamic> story(String headline, int base) => {
      'situation': 'average', 'source': '코트일보', 'headline': headline, 'body': '본문', 'timeLabel': '3분 전',
      'comments': [
        {'id': base, 'kind': 'COMMENT', 'source': '농구마당', 'author': '골밑장인', 'tag': '응원', 'body': '화이팅', 'likes': 56,
          'timeLabel': '5분 전', 'replies': [
            {'id': base + 1, 'kind': 'REPLY', 'source': '농구마당', 'author': '삼점요정', 'tag': '공감', 'body': '222', 'likes': 2,
              'timeLabel': '1분 전', 'replies': []}
          ]},
      ],
    };

Widget app(Widget child) => MaterialApp(theme: buildTheme(Brightness.light), home: Scaffold(body: child));

void main() {
  testWidgets('반응 탭: 기사·댓글·답글, 좋아요 토글, 시즌 바꾸기', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final (api, log, _) = await setup(tester, {
      'GET /api/career/reactions': (req) => req.url.queryParameters['seasonNo'] == '1'
          ? json(200, {'seasons': [{'seasonNo': 2, 'seasonLabel': '2027 시즌'}, {'seasonNo': 1, 'seasonLabel': '2026 시즌'}], 'seasonNo': 1, 'stories': [story('지난 시즌 기사', 10)]})
          : json(200, {'seasons': [{'seasonNo': 2, 'seasonLabel': '2027 시즌'}, {'seasonNo': 1, 'seasonLabel': '2026 시즌'}], 'seasonNo': 2, 'stories': [story('이번 시즌 기사', 20)]}),
    });
    await tester.pumpWidget(app(ReactionTab(api: api)));
    await tester.pumpAndSettle();
    expect(find.text('이번 시즌 기사'), findsOneWidget);
    expect(find.text('222'), findsOneWidget);
    expect(find.text('56'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.favorite_border_rounded).first);
    await tester.pumpAndSettle();
    expect(find.text('57'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.favorite_rounded));
    await tester.pumpAndSettle();
    expect(find.text('56'), findsOneWidget);

    await tester.tap(find.text('2027 시즌'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2026 시즌').last);
    await tester.pumpAndSettle();
    expect(log.last, 'GET /api/career/reactions');
    expect(find.text('지난 시즌 기사'), findsOneWidget);
  });

  testWidgets('반응 탭: 반응이 없으면 빈 상태', (tester) async {
    final (api, _, _) = await setup(tester, {
      'GET /api/career/reactions': (_) => json(200, {'seasons': [], 'seasonNo': null, 'stories': []}),
    });
    await tester.pumpWidget(app(ReactionTab(api: api)));
    await tester.pumpAndSettle();
    expect(find.text('시즌이 끝나면 반응이 올라와요.'), findsOneWidget);
  });

  testWidgets('기록 탭: 트로피 수, 개인상 탭, 필터 합계와 빈 조건', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    Map<String, dynamic> row(int s, String team, String key, int g, int p, double r) => {
          'seasonNo': s, 'seasonLabel': '${2025 + s}', 'teamId': team, 'teamName': team == 'a' ? '용산고' : '광주 피닉스',
          'competitionKey': key, 'competitionName': key == 'l' ? '리그' : '전국대회', 'scope': 'SCHOOL',
          'games': g, 'points': p, 'rebounds': 1, 'assists': 2, 'avgRating': r, 'resultLabel': '1위'};
    await tester.pumpWidget(app(RecordBody(data: {
      'trophyCount': 1, 'awardCount': 1,
      'trophies': [{'kind': 'TROPHY', 'name': '전국대회 우승', 'detail': '우승', 'seasonNo': 1, 'seasonLabel': '2026', 'competitionKey': 't'}],
      'awards': [{'kind': 'AWARD', 'name': '고교 리그 득점왕', 'detail': '경기당 25.0득점', 'seasonNo': 2, 'seasonLabel': '2027', 'competitionKey': null}],
      'rows': [row(1, 'a', 'l', 10, 100, 6.0), row(1, 'a', 't', 5, 50, 7.0), row(2, 'b', 'l', 20, 300, 6.5)],
    })));
    await tester.pumpAndSettle();
    expect(find.text('우승 1회 · 개인상 1회'), findsOneWidget);
    expect(find.text('전국대회 우승'), findsOneWidget);
    expect(find.text('커리어 통산 · 2개 대회 합계'), findsOneWidget);
    expect(find.text('35'), findsOneWidget); // 경기
    expect(find.text('450'), findsOneWidget); // 득점
    expect(find.text('6.43'), findsOneWidget); // (60+35+130)/35
    await tester.tap(find.text('개인상 1'));
    await tester.pumpAndSettle();
    expect(find.text('고교 리그 득점왕'), findsOneWidget);
    await tester.tap(find.text('모든 팀'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('광주 피닉스').last);
    await tester.pumpAndSettle();
    expect(find.text('20'), findsOneWidget);
    await tester.tap(find.text('전체 대회'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('전국대회').last);
    await tester.pumpAndSettle();
    expect(find.text('이 조건의 기록이 없어요.'), findsOneWidget);
  });
}
