import 'package:bench_mvp_app/screens/info/info_screens.dart';
import 'package:bench_mvp_app/services/app_settings.dart';
import 'package:bench_mvp_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'flow_test.dart' show json, setup;

final notices = [
  {'id': 2, 'date': '2026-11-11', 'emoji': '🏆', 'title': '랭킹이 열렸어요'},
  {'id': 1, 'date': '2026-11-10', 'emoji': '🎉', 'title': '시작했어요'},
];

void main() {
  testWidgets('상단 줄: 안 읽은 공지 빨간 점 → 공지 열고 읽으면 사라짐, 설정에서 화면 모드 바꾸기', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final (api, _, _) = await setup(tester, {
      'GET /api/notices': (_) => json(200, notices),
      'GET /api/notices/2': (_) => json(200, {...notices.first, 'body': '## 자동 등록\n은퇴하면 들어가요.'}),
      'GET /api/notices/1': (_) => json(200, {...notices.last, 'body': '본문'}),
      'PUT /api/settings': (req) => json(200, {'themeMode': 'DARK', 'fontSize': 'NORMAL', 'updatedAt': 'x'}),
    });
    await AppSettings.load();
    AppSettings.readNotices.value = {};
    var restarted = 0;
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Scaffold(body: TopActions(api: api, active: true, onRestart: () => restarted++)),
    ));
    await tester.pumpAndSettle();
    expect(find.byTooltip('공지, 새 글 있음'), findsOneWidget);

    await tester.tap(find.byTooltip('공지, 새 글 있음'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('랭킹이 열렸어요'));
    await tester.pumpAndSettle();
    expect(find.text('자동 등록'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('시작했어요'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.text('공지'))).pop();
    await tester.pumpAndSettle();
    expect(find.byTooltip('공지'), findsOneWidget);

    await tester.tap(find.byTooltip('설정'));
    await tester.pumpAndSettle();
    expect(find.text('은퇴하기'), findsOneWidget);
    await tester.tap(find.text('다크'));
    await tester.pumpAndSettle();
    expect(AppSettings.themeMode.value, ThemeMode.dark);
    await AppSettings.setThemeMode(null, ThemeMode.system);
  });

  testWidgets('설정: 새로운 인생 시작은 확인 뒤 DELETE, 은퇴 커리어에는 은퇴하기 없음', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final (api, log, _) = await setup(tester, {
      'GET /api/notices': (_) => json(200, notices),
      'DELETE /api/career': (_) => json(204, {}),
    });
    var restarted = 0;
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Scaffold(body: TopActions(api: api, active: false, onRestart: () => restarted++)),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('설정'));
    await tester.pumpAndSettle();
    expect(find.text('은퇴하기'), findsNothing);
    await tester.ensureVisible(find.text('새로운 인생 시작'));
    await tester.tap(find.text('새로운 인생 시작'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(log.where((l) => l.startsWith('DELETE')), isEmpty);
    await tester.ensureVisible(find.text('새로운 인생 시작'));
    await tester.tap(find.text('새로운 인생 시작'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('초기화'));
    await tester.pumpAndSettle();
    expect(log, contains('DELETE /api/career'));
    expect(restarted, 1);
  });

  testWidgets('공략: 분류 칩으로 거르고 상세 열기', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final (api, _, _) = await setup(tester, {
      'GET /api/guides': (_) => json(200, [
            {'slug': 'a', 'category': '입문', 'minutes': 2, 'title': '첫 커리어', 'summary': '요약'},
            {'slug': 'b', 'category': '수상', 'minutes': 2, 'title': 'MVP 이야기', 'summary': '요약'},
          ]),
      'GET /api/guides/b': (_) => json(200, {'slug': 'b', 'category': '수상', 'minutes': 2, 'title': 'MVP 이야기', 'body': '## 이번 시즌만\n본문'}),
    });
    await tester.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), home: GuideListScreen(api: api)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('수상'));
    await tester.pumpAndSettle();
    expect(find.text('첫 커리어'), findsNothing);
    await tester.tap(find.text('MVP 이야기'));
    await tester.pumpAndSettle();
    expect(find.text('이번 시즌만'), findsOneWidget);
  });
}
