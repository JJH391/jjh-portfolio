import 'package:bench_mvp_app/main.dart';
import 'package:bench_mvp_app/screens/ranking_screen.dart';
import 'package:bench_mvp_app/screens/result/season_result_screen.dart';
import 'package:bench_mvp_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'flow_test.dart' show career, json, setup;

Map<String, dynamic> result({Map<String, dynamic>? national}) => {
      'seasonNo': 3, 'seasonLabel': '2028', 'stageLabel': '고3', 'games': 30, 'starts': 28, 'points': 450, 'rebounds': 120,
      'assists': 90, 'steals': 31, 'blocks': 7, 'avgRating': 7.1, 'teamRank': 2, 'ovrStart': 60, 'ovrEnd': 64,
      'injury': null, 'earnings': 0, 'competitions': [], 'awards': [], 'national': national,
      'attributes': [
        {'attribute': 'SHOOTING', 'value': 62, 'delta': 2, 'focus': true},
      ],
    };

final reactions = {
  'seasons': [{'seasonNo': 3, 'seasonLabel': '2028 시즌'}],
  'seasonNo': 3,
  'stories': [
    {'situation': 'good', 'source': '농구일보', 'headline': '고3 가드의 놀라운 성장', 'body': 'x', 'timeLabel': '1시간 전',
      'comments': [{'id': 1, 'kind': 'COMMENT', 'source': 'x', 'author': '팬1', 'tag': null, 'body': '내년이 기대돼요', 'likes': 3, 'timeLabel': '1분 전', 'replies': []}]},
  ],
};

void main() {
  testWidgets('N2: 대표팀 대회에 나간 시즌이면 대표팀 결과 먼저 → 정규시즌 결과(자세한 기록·반응)', (tester) async {
    final (api, log, _) = await setup(tester, {
      'GET /api/career': (_) => json(200, career('result')),
      'GET /api/career/season/result': (_) => json(200, result(national: {
            'name': '2027 FIBA U19 농구 월드컵', 'teamName': '대한민국 대표팀', 'aMatch': false, 'games': 7, 'starts': 7,
            'points': 98, 'rebounds': 20, 'assists': 31, 'steals': 9, 'blocks': 1, 'avgRating': 7.4, 'resultLabel': '준우승',
          })),
      'GET /api/career/reactions': (_) => json(200, reactions),
    });
    await tester.pumpWidget(BenchMvpApp(api: api));
    await tester.pumpAndSettle();
    expect(find.text('2027 FIBA U19 농구 월드컵'), findsOneWidget);
    expect(find.text('준우승'), findsOneWidget);
    expect(find.text('14.0'), findsOneWidget); // 경기당 득점 98/7
    await tester.tap(find.text('정규시즌 결과 보기'));
    await tester.pumpAndSettle();
    expect(find.text('고3 시즌이 끝났어요'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('이번 시즌 반응'), 300);
    expect(find.text('자세한 기록'), findsOneWidget);
    expect(find.text('15.0'), findsOneWidget); // 경기당 득점 450/30
    expect(find.text('31 · 7'), findsOneWidget); // 스틸 · 블록
    expect(find.text('고3 가드의 놀라운 성장'), findsOneWidget);
    expect(find.text('“내년이 기대돼요”'), findsOneWidget);
    expect(log, contains('GET /api/career/reactions'));
  });

  testWidgets('대표팀 대회가 없으면 바로 정규시즌 결과', (tester) async {
    final (api, _, _) = await setup(tester, {
      'GET /api/career': (_) => json(200, career('result')),
      'GET /api/career/season/result': (_) => json(200, result()),
      'GET /api/career/reactions': (_) => json(500, {'code': 'X', 'message': 'x', 'fieldErrors': {}}),
    });
    await tester.pumpWidget(BenchMvpApp(api: api));
    await tester.pumpAndSettle();
    expect(find.text('정규시즌 결과 보기'), findsNothing);
    expect(find.text('고3 시즌이 끝났어요'), findsOneWidget);
    expect(find.text('이번 시즌 반응'), findsNothing); // 반응을 못 불러와도 결과는 보인다
  });

  testWidgets('지난 시즌 다시 보기: seasonNo로 불러오고 닫기·뒤로가기로 나간다(ack 없음)', (tester) async {
    String? query;
    final (api, log, _) = await setup(tester, {
      'GET /api/career/season/result': (req) {
        query = req.url.query;
        return json(200, result());
      },
      'GET /api/career/reactions': (req) => json(200, reactions),
    });
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Builder(
          builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => SeasonResultScreen(api: api, seasonNo: 3))),
                  child: const Text('열기'),
                ),
              )),
    ));
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    expect(query, 'seasonNo=3');
    expect(find.text('2028 · 고3 시즌 기록'), findsOneWidget);
    await tester.tap(find.text('닫기'));
    await tester.pumpAndSettle();
    expect(find.text('열기'), findsOneWidget);
    expect(log, isNot(contains('POST /api/career/season/ack')));
  });

  testWidgets('랜딩 위쪽 공지·설정 아이콘, 랜덤은 포지션·국적·시작 국가·학교까지 채운다', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final (api, log, _) = await setup(tester, {
      'GET /api/career': (_) => json(404, {'code': 'NO_CAREER', 'message': 'x', 'fieldErrors': {}}),
      'GET /api/career/retirement': (_) => json(404, {'code': 'NOT_FOUND', 'message': 'x', 'fieldErrors': {}}),
      'GET /api/rankings/today-top': (_) => json(200, []),
      'GET /api/notices': (_) => json(200, []),
      'GET /api/schools': (req) => json(200, {'items': [
            {'id': '${req.url.queryParameters['country']}-a', 'name': '${req.url.queryParameters['country']} 학교', 'subtitle': '', 'logoUrl': null},
          ]}),
    });
    await tester.pumpWidget(BenchMvpApp(api: api));
    await tester.pumpAndSettle();
    expect(find.byTooltip('공지'), findsOneWidget);
    expect(find.byTooltip('설정'), findsOneWidget);
    await tester.tap(find.byTooltip('설정'));
    await tester.pumpAndSettle();
    expect(find.text('설정 및 저장'), findsOneWidget);
    expect(find.text('은퇴하기'), findsNothing); // 랜딩에는 진행 중 커리어가 없다
    Navigator.of(tester.element(find.text('설정 및 저장'))).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('새로운 인생 시작하기'));
    await tester.pumpAndSettle();
    if (find.text('이 아바타로 할게요').evaluate().isNotEmpty) {
      await tester.tap(find.text('이 아바타로 할게요'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('랜덤'));
    await tester.pumpAndSettle();
    final name = tester.widget<TextField>(find.widgetWithText(TextField, '이름')).controller!.text;
    expect(name, isNotEmpty);
    expect(find.textContaining(' 학교'), findsOneWidget); // 뽑힌 시작 국가의 학교
  });

  testWidgets('랭킹: 선수를 누르면 기록 시트(통산·경기당), 내 기록이면 은퇴 요약 버튼', (tester) async {
    Map<String, dynamic> entry(int rank, String name, bool mine) => {
          'id': rank, 'careerId': 10 + rank, 'nickname': name, 'position': 'PG', 'nationality': 'KR', 'avatarId': 1,
          'mvpCount': 2, 'peakOvr': 88, 'awardCount': 5, 'careerPoints': 9000, 'seasons': 14, 'games': 600, 'trophyCount': 3,
          'oneClub': true, 'registeredAt': '2026-11-12T10:00', 'rank': rank, 'mine': mine,
          'stats': {'rebounds': 2000, 'assists': 3000, 'steals': 500, 'blocks': 40, 'avgRating': 7.3},
        };
    final (api, _, _) = await setup(tester, {
      'GET /api/rankings': (_) => json(200, {
            'date': '2026-11-12', 'dates': [{'date': '2026-11-12', 'label': '오늘 11.12'}], 'aggregatedAt': '10:00', 'total': 2,
            'best5': [
              {'position': 'PG', 'entry': entry(1, '가드왕', false)},
              {'position': 'SG', 'entry': null}, {'position': 'SF', 'entry': null}, {'position': 'PF', 'entry': null}, {'position': 'C', 'entry': null},
            ],
            'top100': [entry(1, '가드왕', false), entry(2, '나의선수', true)],
            'mine': [],
          }),
    });
    await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: RankingScreen(api: api, initialTab: 1)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('나의선수'));
    await tester.pumpAndSettle();
    expect(find.text('2위 · 나의선수'), findsOneWidget);
    expect(find.text('9000 (경기당 15.0)'), findsOneWidget);
    expect(find.text('500 · 40'), findsOneWidget);
    expect(find.text('내 은퇴 요약 보기'), findsOneWidget);
    await tester.tap(find.byTooltip('닫기').last);
    await tester.pumpAndSettle();
    // 베스트 5 코트의 선수도 누를 수 있다
    await tester.tap(find.text('베스트 5'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('가드왕'));
    await tester.pumpAndSettle();
    expect(find.text('1위 · 가드왕'), findsOneWidget);
    expect(find.text('내 은퇴 요약 보기'), findsNothing);
  });
}
