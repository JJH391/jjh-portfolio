import 'dart:convert';

import 'package:bench_mvp_app/main.dart';
import 'package:bench_mvp_app/models/creation.dart';
import 'package:bench_mvp_app/screens/create/focus_step.dart';
import 'package:bench_mvp_app/screens/create/pick_sheet.dart';
import 'package:bench_mvp_app/services/api_client.dart';
import 'package:bench_mvp_app/services/session_store.dart';
import 'package:bench_mvp_app/widgets/avatar_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response json(int status, Object body) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status, headers: {'content-type': 'application/json'});

Map<String, dynamic> batch(int no, String position, int firstId) => {
      'batchNo': no,
      'position': position,
      'expiresAt': DateTime.now().add(const Duration(minutes: 30)).toIso8601String(),
      'candidates': [
        for (var i = 0; i < 3; i++)
          {
            'id': firstId + i,
            'slot': i + 1,
            'styleId': 's$i',
            'styleName': ['퓨어 포인트가드', '스피드 가드', '3&D 가드'][i],
            'keywords': ['패스', '센스'],
            'attributes': {'speed': 40, 'shooting': 42, 'passing': 52, 'dribbling': 46, 'defense': 30, 'physical': 30},
            'topAttributes': ['passing', 'dribbling'],
            'ovr': 45,
          }
      ],
    };

void main() {
  test('능력치 화면 이름: physical은 점프력(2026-11-12 피드백)', () {
    expect(attributeLabels['physical'], '점프력');
    expect(attributeLabels.values, isNot(contains('피지컬')));
    expect(attributeHint, startsWith('점프력:'));
  });
  test('집중 육성: 3번째를 누르면 가장 먼저 고른 것이 해제, 다시 누르면 해제', () {
    var s = toggleFocus([], 'speed');
    s = toggleFocus(s, 'passing');
    expect(toggleFocus(s, 'defense'), ['passing', 'defense']);
    expect(toggleFocus(s, 'speed'), ['passing']);
  });

  test('학교 검색: 포함 또는 초성', () {
    expect(matchesSearch('용산고등학교', '용산'), isTrue);
    expect(matchesSearch('용산고등학교', 'ㅇㅅ'), isTrue);
    expect(matchesSearch('용산고등학교', 'ㄱㅇ'), isFalse);
    expect(matchesSearch('Lakeview Prep', 'lake'), isTrue);
  });

  test('선수 만들기 본문: 이름 공백 제거, 등번호 비면 9, 집중 육성 대문자', () {
    final d = CreationDraft()
      ..nickname = '  김준우 '
      ..jerseyNumber = null
      ..schoolId = 'kr-yongsan-hs'
      ..candidateId = 7
      ..trainingTargets = ['passing', 'dribbling'];
    expect(d.toCreateBody(), {
      'candidateId': 7,
      'nickname': '김준우',
      'jerseyNumber': 9,
      'avatarId': 1,
      'hand': 'RIGHT',
      'nationality': 'KR',
      'startCountry': 'KR',
      'schoolId': 'kr-yongsan-hs',
      'trainingTargets': ['PASSING', 'DRIBBLING'],
    });
  });

  test('임시 저장 복원: 형식이 틀린 항목은 기본값', () {
    final d = CreationDraft.fromJson({'nickname': 'A', 'position': 'XX', 'avatarId': 99, 'trainingTargets': ['speed', 'bad', 'shooting', 'defense']});
    expect(d.nickname, 'A');
    expect(d.position, 'PG');
    expect(d.avatarId, 1);
    expect(d.trainingTargets, ['speed', 'shooting']);
  });

  testWidgets('랜딩 → 4단계 → 확인 시트 → 선수 만들기와 고1 시즌 진행', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 900));
    // 랜딩 히어로는 계속 반복하므로 이 흐름 시험에서는 OS "애니메이션 제거"를 켠다.
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final log = <String>[];
    Map<String, dynamic>? createBody;
    var created = false;
    SharedPreferences.setMockInitialValues({'accessToken': 'saved', 'deviceUuid': 'd'});
    final session = await SessionStore.open();
    final api = ApiClient(
      baseUrl: 'http://test',
      session: session,
      client: MockClient((req) async {
        final key = '${req.method} ${req.url.path}';
        log.add(key);
        switch (key) {
          case 'GET /api/career':
            return created
                ? json(200, {'flowStage': 'result'})
                : json(404, {'code': 'NO_CAREER', 'message': 'x', 'fieldErrors': {}});
          case 'GET /api/career/retirement':
            return json(404, {'code': 'NOT_FOUND', 'message': 'x', 'fieldErrors': {}});
          case 'GET /api/schools':
            return json(200, {
              'items': [
                {'id': 'kr-yongsan-hs', 'name': '용산고등학교', 'subtitle': '고교 · 서울', 'logoUrl': null}
              ]
            });
          case 'GET /api/career/candidates':
            return json(404, {'code': 'CANDIDATE_EXPIRED', 'message': 'x', 'fieldErrors': {}});
          case 'POST /api/career/candidates':
            return json(201, batch(1, 'PG', 11));
          case 'POST /api/career':
            createBody = jsonDecode(req.body) as Map<String, dynamic>;
            created = true;
            return json(201, {'flowStage': 'ready'});
          case 'GET /api/career/season/result':
            return json(200, jsonDecode(r'''{"seasonNo":1,"seasonLabel":"2026","stageLabel":"고1","teamName":"용산고등학교","games":30,"starts":27,"points":274,"rebounds":198,"assists":41,"avgRating":6.6,"teamRank":9,"ovrStart":45,"ovrEnd":53,"attributes":[{"attribute":"SHOOTING","value":60,"delta":12,"focus":false},{"attribute":"PHYSICAL","value":52,"delta":0,"focus":true}],"competitions":[{"name":"전국 고교 농구대회","teamName":"용산고등학교","games":1,"points":8,"assists":1,"resultLabel":"32강"}],"injury":null,"earnings":0}''') as Object);
          case 'POST /api/career/season/advance':
            return json(200, {});
        }
        return json(404, {'code': 'NOT_FOUND', 'message': 'x', 'fieldErrors': {}});
      }),
    );

    await tester.pumpWidget(BenchMvpApp(api: api));
    await tester.pumpAndSettle();
    await tester.tap(find.text('새로운 인생 시작하기'));
    await tester.pumpAndSettle();

    // C2: 이름이 비면 다음 비활성
    expect(tester.widget<AnimatedOpacity>(find.ancestor(of: find.text('다음'), matching: find.byType(AnimatedOpacity)).first).opacity, .4);
    // 깨진 글자(U+FFFD)가 들어오면 바로 안내(2026-11-11 에뮬레이터 PC 키보드 한글)
    await tester.enterText(find.widgetWithText(TextField, '이름'), '�한�');
    await tester.pump();
    expect(find.text('글자가 깨져 들어왔어요. 지우고 다시 입력해 주세요.'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, '이름'), '김준우');
    await tester.pump();
    expect(find.text('글자가 깨져 들어왔어요. 지우고 다시 입력해 주세요.'), findsNothing);
    expect(find.text('김준우'), findsOneWidget); // 한글 이름은 그대로 들어간다
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();

    // C3: 첫 후보가 기본 선택
    expect(find.text('플레이 스타일을 골라 주세요'), findsOneWidget);
    await tester.tap(find.text('스피드 가드'));
    await tester.pump();
    await tester.tap(find.text('이 스타일로 할게요'));
    await tester.pumpAndSettle();

    // C4: 0개면 비활성, 패스 선택
    await tester.tap(find.text('패스'));
    await tester.pump();
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();

    // 아바타 → 확인 시트
    await tester.tap(find.byWidgetPredicate((w) => w is AvatarTile && w.avatarId == 3 && w.showNumber));
    await tester.pump();
    await tester.tap(find.text('이 아바타로 할게요'));
    await tester.pumpAndSettle();
    expect(find.text('고1 시즌 시작'), findsOneWidget);
    expect(find.text('240 · 45'), findsOneWidget);
    await tester.tap(find.text('고1 시즌 시작'));
    await tester.pumpAndSettle();

    expect(createBody, {
      'candidateId': 12,
      'nickname': '김준우',
      'jerseyNumber': 9,
      'avatarId': 3,
      'hand': 'RIGHT',
      'nationality': 'KR',
      'startCountry': 'KR',
      'schoolId': 'kr-yongsan-hs',
      'trainingTargets': ['PASSING'],
    });
    expect(log, containsAllInOrder(['POST /api/career', 'POST /api/career/season/advance', 'GET /api/career']));
    expect(find.text('고1 시즌이 끝났어요'), findsOneWidget); // 시즌 결과 화면
    expect(session.readJson(CreationDraft.storageKey), isNull);
    expect(session.readJson(CreationDraft.lastSetupKey)!['styleName'], '스피드 가드');
  });
}
