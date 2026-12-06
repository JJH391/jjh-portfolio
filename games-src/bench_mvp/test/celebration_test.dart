import 'package:bench_mvp_app/main.dart';
import 'package:bench_mvp_app/theme/app_theme.dart';
import 'package:bench_mvp_app/widgets/celebration.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'flow_test.dart' show career, json, setup;

/// 번들 C: 커리어 등급, 테두리 반짝임·등급 도착·폭죽(정해진 횟수 뒤 멈춤), MVP 효과.
void main() {
  Map<String, dynamic> s({int peak = 60, List<String> awards = const [], int proGames = 0}) =>
      {'peakOvr': peak, 'awards': awards, 'proTotals': {'games': proGames}};

  test('커리어 등급 규칙', () {
    expect(careerGrade(s(awards: ['KBL MVP (2035)'])), ('S', '레전드'));
    expect(careerGrade(s(peak: 91)), ('S', '레전드'));
    expect(careerGrade(s(peak: 83)), ('A', '올스타'));
    expect(careerGrade(s(awards: ['a', 'b', 'c'])), ('A', '올스타'));
    expect(careerGrade(s(peak: 72)), ('B', '주전급'));
    expect(careerGrade(s(proGames: 250)), ('B', '주전급'));
    expect(careerGrade(s(proGames: 10)), ('C', '롤 플레이어'));
    expect(careerGrade(s()), ('D', '유망주'));
  });

  testWidgets('연출은 끝나면 멈춘다(pumpAndSettle이 끝남), 등급 배지가 보인다', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: const Scaffold(
        body: Stack(children: [
          ShineBorder(radius: 20, color: Colors.amber, child: SizedBox(width: 300, height: 200, child: GradeBadge(letter: 'S', label: '레전드'))),
          Positioned.fill(child: Fireworks()),
        ]),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(CustomPaint), findsWidgets);
    await tester.pumpAndSettle(); // 무한 반복이면 여기서 시간 초과
    expect(find.text('레전드'), findsOneWidget);
    expect(find.bySemanticsLabel('커리어 등급 S, 레전드'), findsOneWidget);
  });

  testWidgets('MVP 시즌 결과: "시즌 MVP에 올랐어요!"와 수상 목록', (tester) async {
    final (api, _, _) = await setup(tester, {
      'GET /api/career': (_) => json(200, career('result')),
      'GET /api/career/season/result': (_) => json(200, {
            'seasonNo': 9, 'seasonLabel': '2034', 'stageLabel': 'KBL', 'games': 54, 'starts': 54, 'points': 1200,
            'rebounds': 300, 'assists': 400, 'steals': 80, 'blocks': 10, 'avgRating': 8.1, 'teamRank': 1,
            'ovrStart': 85, 'ovrEnd': 87, 'injury': null, 'earnings': 0, 'competitions': [], 'national': null,
            'awards': [
              {'kind': 'AWARD', 'name': 'KBL MVP', 'detail': '평점 8.1'},
              {'kind': 'TROPHY', 'name': 'KBL 정규리그 1위', 'detail': null},
            ],
            'attributes': [{'attribute': 'SHOOTING', 'value': 88, 'delta': 1, 'focus': true}],
          }),
    });
    await tester.pumpWidget(BenchMvpApp(api: api));
    await tester.pumpAndSettle();
    expect(find.text('시즌 MVP에 올랐어요!'), findsOneWidget);
    expect(find.text('KBL MVP'), findsOneWidget);
    expect(find.byType(Fireworks), findsOneWidget);
  });
}
