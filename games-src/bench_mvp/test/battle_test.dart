import 'dart:convert';

import 'package:bench_mvp_app/screens/battle/battle_screens.dart';
import 'package:bench_mvp_app/services/api_client.dart';
import 'package:bench_mvp_app/services/session_store.dart';
import 'package:bench_mvp_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 대결 1단계 V0-1 → V1 → V2 → V3(pvp-설계.md 5장).
http.Response json(int status, Object body) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status, headers: {'content-type': 'application/json'});

Map<String, dynamic> player(int id, String name, String status, int ovr) =>
    {'careerId': id, 'nickname': name, 'position': 'C', 'ovr': ovr, 'status': status, 'avatarId': 3, 'attrs': [50, 55, 45, 40, 60, 62]};

Map<String, dynamic> opp(int id, String name, {bool available = true}) => {
      'entryId': id, 'nickname': name, 'position': 'PG', 'peakOvr': 71, 'avatarId': 5, 'nationality': 'KR',
      'attrs': [70, 72, 80, 75, 50, 45], 'demo': true, 'available': available,
      'reason': available ? null : '오늘 이미 대결했어요', 'winChance': 35,
    };

Map<String, dynamic> opponents(int meId) => {
      'myPlayers': [player(514, '정서준', 'ACTIVE', 61), player(483, '정서준이', 'RETIRED', 64)],
      'me': meId == 483 ? player(483, '정서준이', 'RETIRED', 64) : player(514, '정서준', 'ACTIVE', 61),
      'suggested': [opp(12, '시연용 한서진')],
      'items': [opp(12, '시연용 한서진'), opp(13, '시연용 도윤재', available: false)],
      'page': 0,
      'total': 2,
    };

const battle = {
  'id': 7, 'battleDate': '2026-11-13', 'result': 'WIN', 'myScore': 98, 'oppScore': 94,
  'quarters': [
    {'my': 24, 'opp': 20}, {'my': 22, 'opp': 26}, {'my': 25, 'opp': 23}, {'my': 21, 'opp': 21}, {'my': 6, 'opp': 4},
  ],
  'overtimes': 1,
  'me': {'careerId': 483, 'entryId': null, 'nickname': '정서준이', 'position': 'C', 'ovr': 64, 'avatarId': 3, 'status': 'RETIRED',
      'points': 27, 'rebounds': 12, 'assists': 3, 'steals': 1, 'blocks': 2},
  'opp': {'careerId': null, 'entryId': 12, 'nickname': '시연용 한서진', 'position': 'PG', 'ovr': 71, 'avatarId': 5, 'status': 'RANKED',
      'points': 24, 'rebounds': 3, 'assists': 9, 'steals': 2, 'blocks': 0},
  'highlights': ['1쿼터는 정서준이 팀이 24:20로 앞섰어요.', '승부는 연장까지 이어졌어요.', '최종 점수 98:94, 정서준이 팀 승리.'],
  'reward': null,
};

Future<(ApiClient, List<String>)> setup(WidgetTester tester, Size size) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  SharedPreferences.setMockInitialValues({'accessToken': 'saved', 'deviceUuid': 'd'});
  final session = await SessionStore.open();
  final log = <String>[];
  final api = ApiClient(
    baseUrl: 'http://test',
    session: session,
    client: MockClient((req) async {
      log.add('${req.method} ${req.url.path}${req.url.query.isEmpty ? '' : '?${req.url.query}'}${req.body.isEmpty ? '' : ' ${req.body}'}');
      if (req.method == 'GET' && req.url.path == '/api/battles/opponents') {
        return json(200, opponents(int.tryParse(req.url.queryParameters['myCareerId'] ?? '') ?? 514));
      }
      if (req.method == 'POST' && req.url.path == '/api/battles') return json(201, battle);
      return json(404, {'code': 'NOT_FOUND', 'message': 'x', 'fieldErrors': {}});
    }),
  );
  return (api, log);
}

Widget wrap(ApiClient api, {Brightness b = Brightness.light, double scale = 1}) => MaterialApp(
      theme: buildTheme(b),
      builder: (context, child) =>
          MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
      home: Scaffold(body: Builder(builder: (context) => Center(child: TextButton(onPressed: () => openBattle(context, api), child: const Text('열기'))))),
    );

void main() {
  testWidgets('내 선수 고르기 → 상대 → 확인 시트 → 결과(쿼터·연장·하이라이트)', (tester) async {
    final (api, log) = await setup(tester, const Size(400, 1400));
    await tester.pumpWidget(wrap(api));
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();

    // V0-1: 내 선수가 2명이라 먼저 고른다
    expect(find.text('어떤 선수로 나갈까요?'), findsOneWidget);
    expect(find.text('은퇴 · OVR 64'), findsOneWidget);
    await tester.tap(find.text('정서준이'));
    await tester.pumpAndSettle();
    expect(log, contains('GET /api/battles/opponents?myCareerId=483'));

    // V1: 비슷한 상대 + 전체, 대결한 상대는 흐리고 이유
    expect(find.text('상대 고르기'), findsOneWidget);
    expect(find.text('내 선수 · 은퇴 · OVR 64'), findsOneWidget);
    expect(find.text('비슷한 상대'), findsOneWidget);
    expect(find.text('오늘 이미 대결했어요'), findsOneWidget);
    expect(find.text('선수 바꾸기'), findsOneWidget);

    // V2: 능력치 6개 비교, 예상 승률
    await tester.tap(find.text('시연용 한서진').first);
    await tester.pumpAndSettle();
    expect(find.text('정서준이 vs 시연용 한서진'), findsOneWidget);
    expect(find.text('점프력'), findsOneWidget);
    expect(find.textContaining('예상 승률 35% · 예상일'), findsOneWidget);
    await tester.ensureVisible(find.text('대결 시작'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('대결 시작'));
    await tester.pumpAndSettle();
    expect(log.where((l) => l.startsWith('POST /api/battles')).single, contains('"myCareerId":483,"opponentEntryId":12'));

    // V3
    expect(find.text('승리'), findsOneWidget);
    expect(find.text('98 : 94'), findsOneWidget);
    expect(find.text('연장'), findsOneWidget);
    expect(find.text('합계'), findsOneWidget);
    expect(find.text('승부는 연장까지 이어졌어요.'), findsOneWidget);
    expect(find.text('리바운드'), findsNWidgets(2));
    await tester.tap(find.text('닫기'));
    await tester.pumpAndSettle();
    expect(find.text('열기'), findsOneWidget);
  });

  for (final b in Brightness.values) {
    testWidgets('글자 1.3배·360dp(${b.name}): V0-1·V1·V2·V3 넘침 없음', (tester) async {
      final (api, _) = await setup(tester, const Size(360, 1400));
      await tester.pumpWidget(wrap(api, b: b, scale: 1.3));
      await tester.tap(find.text('열기'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('정서준'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('시연용 한서진').first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('대결 시작'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('대결 시작'));
      await tester.pumpAndSettle();
      expect(find.text('98 : 94'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
