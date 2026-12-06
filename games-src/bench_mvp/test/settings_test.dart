import 'package:bench_mvp_app/main.dart';
import 'package:bench_mvp_app/screens/home/reaction_tab.dart';
import 'package:bench_mvp_app/screens/home/record_tab.dart';
import 'package:bench_mvp_app/screens/home/season_tab.dart';
import 'package:bench_mvp_app/screens/info/info_screens.dart';
import 'package:bench_mvp_app/screens/landing_screen.dart';
import 'package:bench_mvp_app/screens/ranking_screen.dart';
import 'package:bench_mvp_app/screens/retirement_screen.dart';
import 'package:bench_mvp_app/screens/splash_screen.dart';
import 'package:bench_mvp_app/services/api_client.dart';
import 'package:bench_mvp_app/services/app_settings.dart';
import 'package:bench_mvp_app/services/network_guard.dart';
import 'package:bench_mvp_app/services/session_store.dart';
import 'package:bench_mvp_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'flow_test.dart' show career, json, setup;
import 'national_test.dart' as nat;
import 'pro_tab_test.dart' as pro;
import 'ranking_test.dart' as rk;
import 'records_reactions_test.dart' as rr;
import 'retirement_test.dart' as rt;

void main() {
  // 시험 환경에는 래스터 신호가 없으므로 첫 프레임 끝을 대신 쓴다
  setUp(() => SplashScreen.firstShown = () async {}); // 바로 이어서 기다리는 endOfFrame이 첫 프레임 역할을 한다
  tearDown(() async {
    AppSettings.themeMode.value = ThemeMode.system;
    AppSettings.fontSize.value = FontSize.normal;
    NetworkGuard.enabled = false;
  });

  testWidgets('스플래시: 로고·앱 이름 → 게스트·서버 설정 적용(다크·크게)·기기 캐시 → 시작 화면', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final (api, log, _) = await setup(tester, {
      'GET /api/settings': (_) => json(200, {'themeMode': 'DARK', 'fontSize': 'LARGE', 'updatedAt': '2026-11-11T15:00'}),
      'GET /api/career': (_) => json(404, {'code': 'NO_CAREER', 'message': 'x', 'fieldErrors': {}}),
      'GET /api/rankings/today-top': (_) => json(200, []),
      'GET /api/notices': (_) => json(200, []),
    });
    await tester.pumpWidget(BenchMvpApp(api: api, splash: true));
    expect(find.bySemanticsLabel('앱 로고'), findsOneWidget);
    expect(find.text('벤치에서\nNBA MVP까지'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1200));
    expect(find.bySemanticsLabel('앱 로고'), findsOneWidget); // 1.2초에도 아직 스플래시(최소 1.5초)
    await tester.pump(const Duration(seconds: 2)); // 첫 프레임 뒤 1.5초를 넉넉히 넘긴다
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(log.first, 'GET /api/settings');
    expect(AppSettings.themeMode.value, ThemeMode.dark);
    expect(AppSettings.fontSize.value, FontSize.large);
    final p = await SharedPreferences.getInstance();
    expect(p.getString('themeMode'), 'DARK');
    expect(p.getString('fontSize'), 'LARGE');
    expect(find.text('새로운 인생 시작하기'), findsOneWidget); // 랜딩
    // 앱 전체 글자 배율 1.15
    final ctx = tester.element(find.text('새로운 인생 시작하기'));
    expect(MediaQuery.textScalerOf(ctx).scale(10), closeTo(11.5, 0.01));
  });

  testWidgets('스플래시: 설정 API가 실패해도(표 미적용 DB 등) 캐시 값으로 계속', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final (api, _, _) = await setup(tester, {
      'GET /api/settings': (_) => json(500, {'code': 'INTERNAL', 'message': 'x', 'fieldErrors': {}}),
      'GET /api/career': (_) => json(404, {'code': 'NO_CAREER', 'message': 'x', 'fieldErrors': {}}),
    });
    await tester.pumpWidget(BenchMvpApp(api: api, splash: true));
    await tester.pump(const Duration(seconds: 2)); // 첫 프레임 뒤 1.5초를 넉넉히 넘긴다
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('새로운 인생 시작하기'), findsOneWidget);
  });

  testWidgets('네트워크 불가: 시작할 때 연결 실패 → 안내 다이얼로그 → 확인 누르면 앱 종료', (tester) async {
    SharedPreferences.setMockInitialValues({'accessToken': 'saved', 'deviceUuid': 'd'});
    final session = await SessionStore.open();
    final api = ApiClient(baseUrl: 'http://test', session: session,
        client: MockClient((req) async => throw http.ClientException('연결 안 됨')));
    var exited = 0;
    NetworkGuard.enabled = true;
    NetworkGuard.exitApp = () async => exited++;
    await tester.pumpWidget(BenchMvpApp(api: api, splash: true));
    await tester.pump(const Duration(seconds: 2)); // 첫 프레임 뒤 1.5초를 넉넉히 넘긴다
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('인터넷에 연결되지 않았어요'), findsOneWidget);
    expect(find.text('새로운 인생 시작하기'), findsNothing); // 막힌 화면으로 넘어가지 않음
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
    expect(exited, 1);
  });

  testWidgets('설정 시트: 글자 크기 매우 크게 → 즉시 적용·PUT, 서버 실패면 되돌리고 토스트', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    var fail = false;
    final (api, _, bodies) = await setup(tester, {
      'GET /api/notices': (_) => json(200, []),
      'PUT /api/settings': (req) => fail
          ? json(500, {'code': 'INTERNAL', 'message': 'x', 'fieldErrors': {}})
          : json(200, {'themeMode': 'SYSTEM', 'fontSize': 'XLARGE', 'updatedAt': 'x'}),
    });
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Scaffold(body: TopActions(api: api, active: true, onRestart: () {})),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('설정'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('매우 크게'));
    await tester.pumpAndSettle();
    expect(AppSettings.fontSize.value, FontSize.xlarge);
    expect(bodies.last, '{"fontSize":"XLARGE"}');
    fail = true;
    await tester.tap(find.text('작게'));
    await tester.pumpAndSettle();
    expect(AppSettings.fontSize.value, FontSize.xlarge);
    expect(find.text('설정을 저장하지 못했어요'), findsOneWidget);
  });

  // 글자 가장 큰 배율(1.3)에서 주요 화면이 넘치지 않는지(RenderFlex overflow 예외 없음), 폭 360dp
  Future<void> big(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)), child: child!),
      home: screen,
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  testWidgets('매우 크게(1.3)·360dp: 랜딩·시즌 탭·기록·반응·랭킹·은퇴 요약·설정 시트 넘침 없음', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final (api, _, _) = await setup(tester, {
      'GET /api/rankings/today-top': (_) => json(200, []),
      'GET /api/career': (_) => json(200, career('ready')),
      'GET /api/career/season/prepare': (_) => json(200, {...nat.prepare(nat.call), 'pro': pro.pro()}),
      'GET /api/career/reactions': (_) => json(200, {'seasons': [{'seasonNo': 1, 'seasonLabel': '2026 시즌'}], 'seasonNo': 1, 'stories': [rr.story('아주 긴 기사 제목이 두 줄 세 줄로 넘어가도 카드 안에서 잘 줄바꿈되는지 확인', 1)]}),
      'GET /api/rankings': (_) => json(200, rk.board('all')),
      'GET /api/career/retirement': (_) => json(200, rt.summary(1)),
      'GET /api/notices': (_) => json(200, []),
    });
    await tester.binding.setSurfaceSize(const Size(360, 1400));
    await big(tester, LandingScreen(api: api));
    await big(tester, Scaffold(body: SeasonTab(api: api, onRestart: () {})));
    await big(tester, const Scaffold(body: RecordBody(data: {'trophyCount': 0, 'awardCount': 0, 'trophies': [], 'awards': [], 'rows': []})));
    await big(tester, Scaffold(body: ReactionTab(api: api)));
    await big(tester, RankingScreen(api: api));
    await big(tester, RetirementScreen(api: api, careerId: 1));
    await big(tester, Scaffold(body: TopActions(api: api, active: true, onRestart: () {})));
    await tester.tap(find.byTooltip('설정'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
