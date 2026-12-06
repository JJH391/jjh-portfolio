import 'dart:convert';
import 'dart:math';

import 'package:bench_mvp_app/main.dart';
import 'package:bench_mvp_app/screens/start_gate.dart';
import 'package:bench_mvp_app/services/api_client.dart';
import 'package:bench_mvp_app/services/session_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 서버 대신 쓰는 가짜 응답. 경로별로 상태와 본문을 정한다.
MockClient fakeServer(Map<String, http.Response Function(http.Request)> routes, List<String> log) {
  return MockClient((req) async {
    log.add('${req.method} ${req.url.path} auth=${req.headers['Authorization'] != null}');
    final handler = routes['${req.method} ${req.url.path}'];
    if (handler == null) return http.Response('{"code":"NOT_FOUND","message":"x","fieldErrors":{}}', 404);
    return handler(req);
  });
}

http.Response json(int status, Object body) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status, headers: {'content-type': 'application/json'});

http.Response guestOk(http.Request _) =>
    json(200, {'accessToken': 'tok-1', 'tokenType': 'Bearer', 'expiresIn': 3600, 'user': {'id': 'g-1', 'displayName': '게스트'}, 'created': true});

Future<ApiClient> client(Map<String, http.Response Function(http.Request)> routes, List<String> log,
    {Map<String, Object> prefs = const {}}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final session = await SessionStore.open();
  return ApiClient(baseUrl: 'http://test', session: session, client: fakeServer(routes, log));
}

void main() {
  test('UUID v4 형식', () {
    final id = SessionStore.newUuidV4(Random(1));
    expect(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$').hasMatch(id), isTrue);
  });

  test('처음 실행: 기기 UUID로 게스트 시작, 토큰 저장, 커리어 없고 은퇴도 없으면 랜딩', () async {
    final log = <String>[];
    final api = await client({
      'POST /api/auth/guest': guestOk,
      'GET /api/career': (_) => json(404, {'code': 'NO_CAREER', 'message': 'x', 'fieldErrors': {}}),
      'GET /api/career/retirement': (_) => json(404, {'code': 'NOT_FOUND', 'message': 'x', 'fieldErrors': {}}),
    }, log);
    expect(await resolveStart(api), StartDestination.landing);
    expect(api.session.token, 'tok-1');
    expect(log.first, 'POST /api/auth/guest auth=false');
    expect(log[1], 'GET /api/career auth=true');
  });

  test('flowStage로 화면 복원(result, path, ready)', () async {
    for (final entry in {'result': StartDestination.seasonResult, 'path': StartDestination.path, 'ready': StartDestination.home}.entries) {
      final api = await client({
        'GET /api/career': (_) => json(200, {'flowStage': entry.key}),
      }, [], prefs: {'accessToken': 'saved', 'deviceUuid': 'd'});
      expect(await resolveStart(api), entry.value, reason: entry.key);
    }
  });

  test('은퇴 뒤(NO_CAREER + 은퇴 요약 있음)는 은퇴 요약', () async {
    final api = await client({
      'GET /api/career': (_) => json(404, {'code': 'NO_CAREER', 'message': 'x', 'fieldErrors': {}}),
      'GET /api/career/retirement': (_) => json(200, {'careerId': 65}),
    }, [], prefs: {'accessToken': 'saved', 'deviceUuid': 'd'});
    expect(await resolveStart(api), StartDestination.retirementSummary);
  });

  test('토큰 만료(401)면 같은 기기로 다시 받고 1회 재시도', () async {
    final log = <String>[];
    var calls = 0;
    final api = await client({
      'POST /api/auth/guest': guestOk,
      'GET /api/career': (_) => ++calls == 1
          ? json(401, {'code': 'UNAUTHORIZED', 'message': 'x', 'fieldErrors': {}})
          : json(200, {'flowStage': 'ready'}),
    }, log, prefs: {'accessToken': 'expired', 'deviceUuid': 'same-device'});
    expect(await resolveStart(api), StartDestination.home);
    expect(api.session.token, 'tok-1');
    expect(api.session.deviceUuid(), 'same-device');
    expect(log.where((l) => l.startsWith('POST /api/auth/guest')).length, 1);
  });

  test('서버 오류 코드와 fieldErrors를 읽는다', () async {
    final api = await client({
      'POST /api/career': (_) => json(400, {'code': 'VALIDATION_ERROR', 'message': 'x', 'fieldErrors': {'nickname': '이름'}}),
    }, [], prefs: {'accessToken': 'saved', 'deviceUuid': 'd'});
    await expectLater(api.post('/api/career', {}),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'VALIDATION_ERROR').having((e) => e.fieldErrors['nickname'], 'field', '이름')));
  });

  testWidgets('연결 실패면 오류 화면과 다시 시도', (tester) async {
    SharedPreferences.setMockInitialValues({'accessToken': 'saved', 'deviceUuid': 'd'});
    final session = await SessionStore.open();
    final api = ApiClient(
        baseUrl: 'http://test', session: session, client: MockClient((_) async => throw http.ClientException('down')));
    await tester.pumpWidget(BenchMvpApp(api: api));
    await tester.pumpAndSettle();
    expect(find.text('인터넷에 연결되지 않았어요'), findsOneWidget);
    expect(find.text('다시 시도'), findsOneWidget);
  });
}
