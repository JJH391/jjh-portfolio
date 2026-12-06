import 'dart:convert';

import 'package:bench_mvp_app/main.dart';
import 'package:bench_mvp_app/screens/home/path_section.dart';
import 'package:bench_mvp_app/screens/home/turning_point.dart';
import 'package:bench_mvp_app/screens/landing_screen.dart';
import 'package:bench_mvp_app/screens/start_gate.dart';
import 'package:bench_mvp_app/services/api_client.dart';
import 'package:bench_mvp_app/services/session_store.dart';
import 'package:bench_mvp_app/theme/app_theme.dart';
import 'package:bench_mvp_app/widgets/signature_pad.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response json(int status, Object body) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status, headers: {'content-type': 'application/json'});

Map<String, dynamic> career(String stage) => {
      'id': 135, 'flowStage': stage, 'nickname': '경로확인', 'jerseyNumber': 5, 'avatarId': 3, 'position': 'C', 'hand': 'RIGHT',
      'seasonNo': 4, 'seasonLabel': '2029', 'stageLabel': '고3', 'age': 19, 'team': {'name': '용산고등학교'}, 'ovr': 66, 'ovrDelta': 5,
      'totals': {'games': 93, 'points': 1519, 'assists': 227},
    };

final prepare = {
  'lastSeason': null,
  'nextSeason': {'seasonLabel': '2029', 'stageLabel': '고3', 'team': {'name': '용산고등학교'}, 'position': 'C', 'buttonLabel': '고3 시즌 보내기'},
  'pro': null,
  'seasons': [],
};

Future<(ApiClient, List<String>, List<String>)> setup(WidgetTester tester, Map<String, http.Response Function(http.Request)> routes) async {
  await tester.binding.setSurfaceSize(const Size(400, 1200));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  SharedPreferences.setMockInitialValues({'accessToken': 'saved', 'deviceUuid': 'd'});
  final session = await SessionStore.open();
  final log = <String>[];
  final bodies = <String>[];
  final api = ApiClient(
    baseUrl: 'http://test',
    session: session,
    client: MockClient((req) async {
      final key = '${req.method} ${req.url.path}';
      log.add(key);
      if (req.method == 'POST' || req.method == 'PUT') bodies.add(req.body);
      final h = routes[key];
      return h == null ? json(404, {'code': 'NOT_FOUND', 'message': 'x', 'fieldErrors': {}}) : h(req);
    }),
  );
  return (api, log, bodies);
}

void main() {
  testWidgets('시즌 결과: 변화 없음 표시, 뒤로가기 무시, 확인 → ack → 시즌 탭 진로 목록 → 진급 선택 → 시즌 준비', (tester) async {
    var stage = 'result';
    final (api, log, _) = await setup(tester, {
      'GET /api/career': (_) => json(200, career(stage)),
      'GET /api/career/season/result': (_) => json(200, {
            'stageLabel': '고2', 'games': 30, 'starts': 30, 'points': 416, 'assists': 62, 'avgRating': 6.9, 'teamRank': 2,
            'ovrStart': 53, 'ovrEnd': 61, 'injury': null, 'earnings': 0, 'competitions': [],
            'attributes': [
              {'attribute': 'SHOOTING', 'value': 60, 'delta': 4, 'focus': false},
              {'attribute': 'DEFENSE', 'value': 44, 'delta': 0, 'focus': true},
            ],
          }),
      'POST /api/career/season/ack': (_) {
        stage = 'path';
        return json(200, career('path'));
      },
      'GET /api/career/season/prepare': (_) => json(200, prepare),
      'GET /api/career/paths': (_) => json(200, {
            'items': [
              {'id': 40, 'kind': 'PROMOTION', 'title': '고3 진급', 'subtitle': '3학년의 고교 대회와 다음 시즌을 준비합니다.', 'team': {'name': '용산고등학교'}}
            ]
          }),
      'POST /api/career/offers/40/accept': (_) {
        stage = 'ready';
        return json(200, career('ready'));
      },
    });
    await tester.pumpWidget(BenchMvpApp(api: api));
    await tester.pumpAndSettle();
    expect(find.text('고2 시즌이 끝났어요'), findsOneWidget);
    expect(find.text('변화 없음'), findsOneWidget);
    expect(find.text('53 → 61 '), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('고2 시즌이 끝났어요'), findsOneWidget); // 뒤로가기로 건너뛸 수 없다

    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
    expect(find.text('고를 수 있는 길 1개'), findsOneWidget);
    expect(find.text('고3 시즌 보내기'), findsNothing); // 진로를 정하기 전에는 시즌 버튼이 없다

    await tester.tap(find.text('고3 진급'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('선택하기'));
    await tester.pumpAndSettle();
    expect(log, containsAllInOrder(['POST /api/career/season/ack', 'POST /api/career/offers/40/accept']));
    expect(find.text('고3 시즌 보내기'), findsOneWidget);
  });

  testWidgets('계약 시트: 서명 전 계약하기 비활성, 서명하면 활성, 마지막 하나면 거절 버튼 없음', (tester) async {
    final (api, _, _) = await setup(tester, {
      'GET /api/career': (_) => json(200, career('path')),
      'GET /api/career/season/prepare': (_) => json(200, prepare),
      'GET /api/career/paths': (_) => json(200, {
            'items': [
              {'id': 41, 'kind': 'PRO', 'title': '창원 타이탄즈', 'subtitle': '로테이션 · 연봉 1.1억 원', 'team': {'name': '창원 타이탄즈'}}
            ]
          }),
      'GET /api/career/offers/41': (_) => json(200, {
            'id': 41, 'kind': 'PRO', 'title': '창원 타이탄즈', 'team': {'name': '창원 타이탄즈'}, 'role': 'ROTATION',
            'wage': 105000000, 'years': 2, 'fee': 0, 'placement': '1군 출전 경쟁', 'marketValue': 119200000,
            'signatureRequired': true,
            'leagueInfo': {'league': 'KBL(가칭)', 'division': '1부 리그', 'lastSeasonRank': null, 'teamCount': 10},
          }),
    });
    await tester.pumpWidget(BenchMvpApp(api: api));
    await tester.pumpAndSettle();
    expect(find.text('도착한 제안 1개'), findsOneWidget);
    await tester.tap(find.text('창원 타이탄즈'));
    await tester.pumpAndSettle();
    expect(find.text('1억 500만 원'), findsOneWidget);
    expect(find.text('로테이션'), findsOneWidget);
    expect(find.text('거절하기'), findsNothing);
    double opacity() => tester.widget<AnimatedOpacity>(find.ancestor(of: find.text('계약하기'), matching: find.byType(AnimatedOpacity)).first).opacity;
    expect(opacity(), .4);

    await tester.ensureVisible(find.byType(SignaturePad));
    await tester.pumpAndSettle();
    await tester.tap(find.text('여기에 서명해 주세요')); // 점 하나는 서명이 아니다
    await tester.pump();
    expect(opacity(), .4);
    // 손가락으로 그리듯 여러 번 나눠 움직인다
    final g = await tester.startGesture(tester.getCenter(find.byType(SignaturePad)) - const Offset(80, 0));
    for (var i = 0; i < 10; i++) {
      await g.moveBy(const Offset(15, 3));
      await tester.pump();
    }
    await g.up();
    await tester.pump();
    expect(tester.widget<SignaturePad>(find.byType(SignaturePad)).controller.isSigned, isTrue);
    expect(opacity(), 1);
  });

  testWidgets('서명 PNG data URL', (tester) async {
    final sig = SignatureController()..size = const Size(300, 160);
    sig.start(const Offset(10, 10));
    sig.extend(const Offset(200, 80));
    expect(sig.isSigned, isTrue);
    final url = await tester.runAsync(sig.toPngDataUrl);
    expect(url, startsWith('data:image/png;base64,iVBORw0'));
    expect(base64Decode(url!.split(',').last).length, lessThan(200 * 1024));
  });

  testWidgets('은퇴 뒤 시작: 은퇴 요약과 새 커리어 버튼', (tester) async {
    final (api, _, _) = await setup(tester, {
      'GET /api/career': (_) => json(404, {'code': 'NO_CAREER', 'message': 'x', 'fieldErrors': {}}),
      'GET /api/career/retirement': (_) => json(200, {
            'careerId': 135, 'nickname': '경로확인', 'position': 'C', 'jerseyNumber': 5, 'period': '2026–2028', 'seasons': 3,
            'retiredAge': 19, 'proTotals': {'games': 0, 'points': 0, 'rebounds': 0, 'assists': 0, 'avgRating': null},
            'peakOvr': 66, 'peakOvrYear': 2028, 'funds': 0, 'totalEarnings': 0,
            'history': [
              {'seasonLabel': '2026', 'stageLabel': '고1', 'teamName': '용산고등학교', 'games': 30, 'points': 274, 'assists': 41, 'avgRating': 6.6},
              {'seasonLabel': '2027', 'stageLabel': '고2', 'teamName': '용산고등학교', 'games': 30, 'points': 416, 'assists': 62, 'avgRating': 7.0},
            ],
            'trophies': [], 'awards': [], 'similarPlayer': null,
          }),
    });
    await tester.pumpWidget(BenchMvpApp(api: api));
    await tester.pumpAndSettle();
    // 2차 6묶음: 처음 열면 은퇴 스토리가 먼저 뜬다 → ×로 닫고 요약 확인
    expect(find.text('경로확인 선수의 3년 농구 인생이 끝났어요'), findsOneWidget);
    await tester.tap(find.byTooltip('닫기'));
    await tester.pumpAndSettle();
    expect(find.text('경로확인'), findsOneWidget);
    expect(find.text('2026–2028 · 3시즌 · 19세 은퇴'), findsOneWidget);
    expect(find.text('프로 무대에는 서지 못했어요'), findsOneWidget);
    expect(find.text('6.8'), findsOneWidget); // 평균 평점 (6.6 + 7.0) / 2
    expect(find.text('66 · 2028'), findsOneWidget);
    expect(find.text('새 커리어 시작하기'), findsOneWidget);
  });

  testWidgets('시즌 보내기: 진행 연출 화면 → 건너뛰기 → 시즌 결과', (tester) async {
    var stage = 'ready';
    final (api, log, _) = await setup(tester, {
      'GET /api/career': (_) => json(200, career(stage)),
      'GET /api/career/todo': (_) => json(200, {'items': []}),
      'GET /api/career/season/prepare': (_) => json(200, prepare),
      'POST /api/career/season/advance': (_) {
        stage = 'result';
        return json(200, {});
      },
      'GET /api/career/season/result': (_) => json(200, {
            'stageLabel': '고3', 'games': 30, 'starts': 30, 'points': 400, 'assists': 60, 'avgRating': 7.0, 'teamRank': 1,
            'ovrStart': 61, 'ovrEnd': 66, 'injury': null, 'earnings': 0, 'competitions': [], 'attributes': [],
          }),
    });
    await tester.pumpWidget(BenchMvpApp(api: api));
    await tester.pumpAndSettle();
    await tester.tap(find.text('시즌'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('고3 시즌 보내기'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('새 시즌을 준비하고 있어요'), findsOneWidget);
    expect(find.text('2029 시즌 · 용산고등학교'), findsOneWidget);
    await tester.tap(find.text('건너뛰기'));
    await tester.pumpAndSettle();
    expect(log, contains('POST /api/career/season/advance'));
    expect(find.text('고3 시즌이 끝났어요'), findsOneWidget);
  });

  testWidgets('서명 다시 보기: 그린 순서대로 다시 그려진다', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: const Scaffold(
        body: SignatureReplay(strokes: [[Offset(10, 10), Offset(200, 80)]], size: Size(300, 160)),
      ),
    ));
    expect(find.bySemanticsLabel('서명'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('계약했어요 시트: 조사, 계약 카드, 서명 다시 그리기', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: const Scaffold(
        body: ContractNewsSheet(
          nickname: '경로확인',
          signed: ContractSigned(
            offer: {'team': {'name': '인천 스톰즈'}, 'wage': 66000000, 'years': 3, 'role': 'ROTATION'},
            strokes: [[Offset(10, 10), Offset(120, 60)]],
            size: Size(300, 160),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('인천 스톰즈와 계약했어요'), findsOneWidget);
    expect(find.text('경로확인, 인천 스톰즈와 3시즌 계약에 서명'), findsOneWidget);
    expect(find.text('6,600만 원'), findsOneWidget);
    expect(find.bySemanticsLabel('서명'), findsOneWidget);
  });

  testWidgets('랜딩에서 진행 중 커리어가 있으면 바로 "이미 진행 중인 커리어" 시트, 이어하기는 홈', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final (api, log, _) = await setup(tester, {
      'GET /api/career': (_) => json(200, career('ready')),
      'GET /api/career/todo': (_) => json(200, {'items': []}),
    });
    await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: LandingScreen(api: api)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('새로운 인생 시작하기'));
    await tester.pumpAndSettle();
    expect(find.text('이미 진행 중인 커리어가 있어요.'), findsOneWidget);
    expect(find.text('어떤 선수로 살아볼까요?'), findsNothing); // 4단계로 들어가지 않는다
    await tester.tap(find.text('이어하기'));
    await tester.pumpAndSettle();
    expect(find.text('지금 은퇴하기'), findsOneWidget);
  });

  testWidgets('랜딩: 단계 이름을 누르면 그 장면으로, 그림을 누르면 다음 장면', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final (api, _, _) = await setup(tester, {});
    await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: LandingScreen(api: api)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('데뷔'));
    await tester.pumpAndSettle();
    expect(find.text('드디어 코트에 첫발을 내디뎠어요'), findsOneWidget);
    await tester.tap(find.text('우승'));
    await tester.pumpAndSettle();
    expect(find.text('팀을 우승으로 이끌었어요'), findsOneWidget);
    await tester.tap(find.text('팀을 우승으로 이끌었어요'));
    await tester.pumpAndSettle();
    expect(find.text('시즌 MVP에 올랐어요'), findsOneWidget);
    await tester.tap(find.text('시즌 MVP에 올랐어요'));
    await tester.pumpAndSettle();
    expect(find.text('벤치 끝자리에서 첫 시즌을 기다리는 중'), findsOneWidget); // 마지막 다음은 처음
  });

  testWidgets('FORCE_LANDING은 앱을 켠 뒤 처음 한 번만: 이어하기 → 시즌 진행 뒤 랜딩으로 돌아가지 않는다', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    StartGate.debugForceLanding = true;
    StartGate.debugResetForceLanding();
    addTearDown(() {
      StartGate.debugForceLanding = null;
      StartGate.debugResetForceLanding();
    });
    var stage = 'ready';
    final (api, _, _) = await setup(tester, {
      'GET /api/career': (_) => json(200, career(stage)),
      'GET /api/career/todo': (_) => json(200, {'items': []}),
      'GET /api/career/season/prepare': (_) => json(200, prepare),
      'POST /api/career/season/advance': (_) {
        stage = 'result';
        return json(200, {});
      },
      'GET /api/career/season/result': (_) => json(200, {
            'stageLabel': '고3', 'games': 30, 'starts': 30, 'points': 400, 'assists': 60, 'avgRating': 7.0, 'teamRank': 1,
            'ovrStart': 61, 'ovrEnd': 66, 'injury': null, 'earnings': 0, 'competitions': [], 'attributes': [],
          }),
    });
    await tester.pumpWidget(BenchMvpApp(api: api));
    await tester.pumpAndSettle();
    expect(find.text('새로운 인생 시작하기'), findsOneWidget); // 처음 한 번은 랜딩
    await tester.tap(find.text('새로운 인생 시작하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('이어하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('시즌'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('고3 시즌 보내기'));
    await tester.pumpAndSettle();
    expect(find.text('고3 시즌이 끝났어요'), findsOneWidget); // 랜딩이 아니라 시즌 결과
    expect(find.text('새로운 인생 시작하기'), findsNothing);
  });

  testWidgets('시작 화면 오류에서 다시 시도하면 다시 판정한다', (tester) async {
    var calls = 0;
    final (api, _, _) = await setup(tester, {
      'GET /api/career': (_) => ++calls == 1
          ? json(500, {'code': 'INTERNAL_ERROR', 'message': 'x', 'fieldErrors': {}})
          : json(200, career('ready')),
      'GET /api/career/todo': (_) => json(200, {'items': []}),
    });
    await tester.pumpWidget(BenchMvpApp(api: api));
    await tester.pumpAndSettle();
    expect(find.text('일시적인 문제가 생겼어요'), findsOneWidget);
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('지금 은퇴하기'), findsOneWidget);
  });

  testWidgets('전환점: 시즌 탭에서 시트가 자동으로 열리고, 선택하면 즉시 확정 → 나의 선택 → 다음', (tester) async {
    // 시트 등장 연출을 줄이려고 OS "애니메이션 제거"를 켠다
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    var chosen = false;
    final (api, log, bodies) = await setup(tester, {
      'GET /api/career': (_) => json(200, career('path')),
      'GET /api/career/season/prepare': (_) => json(200, prepare),
      'GET /api/career/paths': (_) => json(200, {
            'items': [
              {'id': 40, 'kind': 'PROMOTION', 'title': '고3 진급', 'subtitle': '3학년의 고교 대회와 다음 시즌을 준비합니다.', 'team': {'name': '용산고등학교'}}
            ]
          }),
      'GET /api/career/turning-point': (_) => json(200, {
            'id': 12, 'seasonNo': 2, 'key': 'pilates_offer', 'kind': 'growth', 'status': chosen ? 'CHOSEN' : 'PENDING',
            'title': '필라테스 수업 권유', 'text': '팀 물리치료사가 필라테스를 권해요.', 'imageUrl': null,
            'choices': [
              {'index': 0, 'title': '필라테스를 시작한다', 'hint': '몸의 균형이 좋아져요.'},
              {'index': 1, 'title': '볼 훈련을 한다', 'hint': '공 감각이 다져져요.'},
            ],
            'result': chosen
                ? {'id': 12, 'status': 'CHOSEN', 'choiceIndex': 0, 'choiceTitle': '필라테스를 시작한다', 'effects': [],
                    'moraleDelta': 1, 'fameDelta': 0, 'effectText': '필라테스를 시작한다 · 드리블 +1 · 사기가 올랐어요', 'ovr': 50}
                : null,
          }),
      'POST /api/career/turning-point/choose': (_) {
        chosen = true;
        return json(200, {'id': 12, 'status': 'CHOSEN', 'effectText': '필라테스를 시작한다 · 드리블 +1 · 사기가 올랐어요'});
      },
    });
    TurningPointSection.dismissed.clear();
    await tester.pumpWidget(BenchMvpApp(api: api));
    await tester.pumpAndSettle();
    expect(find.text('진로를 정하면 이번 전환점은 지나가요.'), findsOneWidget); // 시트가 자동으로 열림
    expect(find.text('나중에 생각하기'), findsOneWidget);
    // 그림 상자: pilates_offer → 묶음 athletic 그림. 2:1 상자를 꽉 채우고(cover, 가운데), 움직임·"동작 멈춤" 버튼 없음
    expect(find.byType(TurningArt), findsOneWidget);
    final img = tester.widget<Image>(find.descendant(of: find.byType(TurningArt), matching: find.byType(Image)).first);
    expect(img.fit, BoxFit.cover);
    expect(img.alignment, Alignment.center);
    final box = tester.getSize(find.ancestor(of: find.byType(TurningArt), matching: find.byType(AspectRatio)));
    expect(box.width / box.height, closeTo(2, .01));
    expect(find.text('동작 멈춤'), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
    await tester.tap(find.text('필라테스를 시작한다'));
    await tester.pumpAndSettle();
    expect(bodies.last, '{"choiceIndex":0}');
    expect(find.text('나의 선택'), findsOneWidget);
    expect(find.text('필라테스를 시작한다 · 드리블 +1 · 사기가 올랐어요'), findsOneWidget);
    await tester.ensureVisible(find.text('다음'));
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
    expect(find.text('나의 선택'), findsNothing);
    expect(log.where((l) => l == 'POST /api/career/turning-point/choose').length, 1);
  });

  testWidgets('상점: 확인할 일에서 열기, 자금 부족 토스트, 구매 확인 뒤 구매', (tester) async {
    var bought = false;
    Map<String, dynamic> shop() => {
          'open': true, 'shopSeasonNo': 4, 'funds': bought ? 130500000 : 131000000,
          'purchasedThisSeason': bought ? {'itemKey': 'snapback', 'name': '스냅백 모자', 'price': 500000, 'effectAttr': 'SHOOTING', 'effectValue': 0.25, 'affordable': true} : null,
          'items': [
            {'itemKey': 'snapback', 'name': '스냅백 모자', 'price': 500000, 'effectAttr': 'SHOOTING', 'effectValue': 0.25, 'imageUrl': null, 'affordable': true},
            {'itemKey': 'supercar', 'name': '슈퍼카', 'price': 2500000000, 'effectAttr': 'PASSING', 'effectValue': 1.625, 'imageUrl': null, 'affordable': false},
          ],
        };
    final (api, log, bodies) = await setup(tester, {
      'GET /api/career': (_) => json(200, career('ready')),
      'GET /api/career/todo': (_) => json(200, {
            'items': [
              {'type': 'SHOP', 'title': '새 상품이 입고됐어요', 'subtitle': '모은 돈으로 시즌마다 하나씩 살 수 있어요', 'badge': false}
            ]
          }),
      'GET /api/career/shop': (_) => json(200, shop()),
      'POST /api/career/shop/buy': (_) {
        bought = true;
        return json(200, {'itemKey': 'snapback', 'name': '스냅백 모자', 'price': 500000, 'effectAttr': 'SHOOTING',
          'before': 65.006, 'after': 65.256, 'shown': {'before': 65, 'after': 65}, 'funds': 130500000, 'ovr': 71});
      },
    });
    await tester.pumpWidget(BenchMvpApp(api: api));
    await tester.pumpAndSettle();
    await tester.tap(find.text('새 상품이 입고됐어요'));
    await tester.pumpAndSettle();
    expect(find.text('이번 시즌 입고'), findsOneWidget);
    expect(find.textContaining('1억 3,100만 원', findRichText: true), findsOneWidget);
    await tester.tap(find.text('슈퍼카'));
    await tester.pumpAndSettle();
    expect(find.text('보유 자금이 부족해요.'), findsOneWidget);
    await tester.tap(find.text('스냅백 모자'));
    await tester.pumpAndSettle();
    expect(find.text('스냅백 모자를 살까요?'), findsOneWidget);
    await tester.tap(find.text('구매하기'));
    await tester.pumpAndSettle();
    expect(bodies.last, '{"itemKey":"snapback"}');
    expect(find.text('구매했어요. 슈팅이 올랐어요.'), findsOneWidget);
    expect(find.text('이번 시즌에는 이미 하나를 샀어요.'), findsOneWidget);
  });
}