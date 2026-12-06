import 'dart:convert';

import 'package:bench_mvp_app/models/format.dart';
import 'package:bench_mvp_app/screens/home/home_shell.dart';
import 'package:bench_mvp_app/services/api_client.dart';
import 'package:bench_mvp_app/services/session_store.dart';
import 'package:bench_mvp_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response json(int status, Object body) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status, headers: {'content-type': 'application/json'});

Map<String, dynamic> career(String stage, {int? ovrDelta = 3}) => {
      'id': 134, 'status': 'ACTIVE', 'flowStage': stage, 'nickname': '탭확인', 'jerseyNumber': 7, 'avatarId': 2,
      'position': 'SG', 'hand': 'RIGHT', 'seasonNo': 2, 'seasonLabel': '2027', 'stageLabel': '고2', 'age': 17,
      'team': {'id': 'kr-yongsan-hs', 'name': '용산고등학교', 'logoUrl': null}, 'ovr': 48, 'ovrDelta': ovrDelta,
      'totals': {'games': 30, 'points': 308, 'rebounds': 90, 'assists': 80},
    };

const season = {
  'seasonNo': 1, 'seasonLabel': '2026', 'stageLabel': '고1', 'teamName': '용산고등학교', 'games': 30, 'points': 308,
  'rebounds': 90, 'assists': 80, 'avgRating': 6.5, 'ovrStart': 45, 'ovrEnd': 48,
};

Future<(ApiClient, List<String>)> setup(WidgetTester tester, {required Map<String, http.Response Function()> routes}) async {
  await tester.binding.setSurfaceSize(const Size(400, 1000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  SharedPreferences.setMockInitialValues({'accessToken': 'saved', 'deviceUuid': 'd'});
  final session = await SessionStore.open();
  final log = <String>[];
  final api = ApiClient(
    baseUrl: 'http://test',
    session: session,
    client: MockClient((req) async {
      final key = '${req.method} ${req.url.path}';
      log.add(key);
      final h = routes[key];
      return h == null ? json(404, {'code': 'NOT_FOUND', 'message': 'x', 'fieldErrors': {}}) : h();
    }),
  );
  return (api, log);
}

Widget app(ApiClient api) => MaterialApp(theme: buildTheme(Brightness.light), home: HomeShell(api: api));

void main() {
  test('금액 표시', () {
    expect(formatWon(0), '0원');
    expect(formatWon(5900000), '590만 원');
    expect(formatWon(1234560000), '12억 3,456만 원');
    expect(formatWon(300000000), '3억 원');
  });

  test('받침에 맞는 조사', () {
    expect(withJosa('인천 스톰즈', '와', '과'), '인천 스톰즈와');
    expect(withJosa('광주 피닉스', '가', '이'), '광주 피닉스가');
    expect(withJosa('서울 썬더볼트', '와', '과'), '서울 썬더볼트와');
    expect(withJosa('부산 KCC', '가', '이'), '부산 KCC가');
    expect(withJosa('누리대학교', '와', '과'), '누리대학교와');
    expect(withJosa('한빛 팀', '가', '이'), '한빛 팀이');
  });

  testWidgets('홈: 선수 카드·확인할 일, 시즌 탭에서 시즌 보내기 → 시작 화면 판정(시즌 결과)', (tester) async {
    var advanced = false;
    final (api, log) = await setup(tester, routes: {
      'GET /api/career': () => json(200, career(advanced ? 'result' : 'ready')),
      'GET /api/career/todo': () => json(200, {
            'items': [
              {'type': 'FOCUS', 'title': '집중 육성 중', 'subtitle': '슈팅', 'badge': false}
            ]
          }),
      'GET /api/career/season/prepare': () => json(200, {
            'lastSeason': season,
            'nextSeason': {'seasonLabel': '2027', 'stageLabel': '고2', 'team': {'name': '용산고등학교'}, 'position': 'SG', 'buttonLabel': '고2 시즌 보내기'},
            'pro': null,
            'seasons': [season],
          }),
      'GET /api/career/season/result': () => json(200, jsonDecode(r'''{"seasonNo":1,"seasonLabel":"2026","stageLabel":"고1","teamName":"용산고등학교","games":30,"starts":27,"points":274,"rebounds":198,"assists":41,"avgRating":6.6,"teamRank":9,"ovrStart":45,"ovrEnd":53,"attributes":[{"attribute":"SHOOTING","value":60,"delta":12,"focus":false},{"attribute":"PHYSICAL","value":52,"delta":0,"focus":true}],"competitions":[{"name":"전국 고교 농구대회","teamName":"용산고등학교","games":1,"points":8,"assists":1,"resultLabel":"32강"}],"injury":null,"earnings":0}''') as Object),
      'POST /api/career/season/advance': () {
        advanced = true;
        return json(200, {});
      },
    });
    await tester.pumpWidget(app(api));
    await tester.pumpAndSettle();
    expect(find.text('탭확인'), findsOneWidget);
    expect(find.text('집중 육성 중'), findsOneWidget);
    expect(find.textContaining('지난 시즌보다 +3'), findsOneWidget);

    await tester.tap(find.text('시즌'));
    await tester.pumpAndSettle();
    expect(find.text('6.5'), findsOneWidget);
    await tester.tap(find.text('고2 시즌 보내기'));
    await tester.pumpAndSettle();
    expect(log, containsAllInOrder(['POST /api/career/season/advance', 'GET /api/career']));
    expect(find.text('고1 시즌이 끝났어요'), findsOneWidget); // 시즌 결과 화면
  });

  testWidgets('확인할 일이 없으면 한 줄 안내, 은퇴 실패는 토스트', (tester) async {
    final (api, log) = await setup(tester, routes: {
      'GET /api/career': () => json(200, career('ready')),
      'GET /api/career/todo': () => json(200, {'items': []}),
      'POST /api/career/retire': () => json(500, {'code': 'INTERNAL_ERROR', 'message': 'x', 'fieldErrors': {}}),
    });
    await tester.pumpWidget(app(api));
    await tester.pumpAndSettle();
    expect(find.text('지금은 확인할 일이 없어요. 시즌 탭에서 다음 시즌을 시작해 보세요.'), findsOneWidget);
    await tester.tap(find.text('지금 은퇴하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
    expect(log, contains('POST /api/career/retire'));
    expect(find.text('은퇴 처리에 실패했어요.'), findsOneWidget);
  });

  testWidgets('선수 탭: 첫 시즌 전에는 증가분을 숨긴다', (tester) async {
    Map<String, dynamic> player(int delta) => {
          'ovr': 45,
          'attributes': [
            {'attribute': 'SHOOTING', 'value': 50, 'delta': delta, 'focus': true}
          ],
          'trainingTargets': ['SHOOTING'],
          'offHand': {'progress': 0.1, 'label': '아직은 주손이 편해요'},
          'profile': {'team': {'name': '용산고등학교'}, 'styleName': '스코어러', 'jerseyNumber': 7, 'hand': 'RIGHT', 'stageLabel': '고1',
            'wage': 0, 'marketValue': 5900000, 'military': '미필', 'condition': '좋음', 'injury': null},
        };
    final (api, _) = await setup(tester, routes: {
      'GET /api/career': () => json(200, career('ready', ovrDelta: null)),
      'GET /api/career/todo': () => json(200, {'items': []}),
      'GET /api/career/player': () => json(200, player(3)),
    });
    await tester.pumpWidget(app(api));
    await tester.pumpAndSettle();
    await tester.tap(find.text('선수'));
    await tester.pumpAndSettle();
    expect(find.text('590만 원'), findsOneWidget);
    expect(find.text('+3'), findsNothing);
    expect(find.text('아직은 주손이 편해요'), findsOneWidget);
  });
}
