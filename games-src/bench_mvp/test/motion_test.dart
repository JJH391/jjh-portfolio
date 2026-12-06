import 'package:bench_mvp_app/theme/app_theme.dart';
import 'package:bench_mvp_app/theme/motion.dart';
import 'package:bench_mvp_app/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget wrap(Widget child, {bool reduce = false}) => MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
          child: Scaffold(body: child),
        ),
      ),
    );

double barValue(WidgetTester tester) => tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value!;

void main() {
  testWidgets('능력치 막대는 0에서 값까지 차오른다', (tester) async {
    await tester.pumpWidget(wrap(const StatBar(label: '슈팅', value: 60)));
    expect(barValue(tester), 0);
    await tester.pump(const Duration(milliseconds: 300));
    expect(barValue(tester), inExclusiveRange(0, .6));
    await tester.pumpAndSettle();
    expect(barValue(tester), closeTo(.6, 1e-9));
  });

  testWidgets('모션 줄이기면 막대·카운트업이 바로 최종 상태', (tester) async {
    await tester.pumpWidget(wrap(
      Column(children: [
        const StatBar(label: '슈팅', value: 60),
        CountUp(from: 45, to: 53, style: AppText.title),
      ]),
      reduce: true,
    ));
    expect(barValue(tester), closeTo(.6, 1e-9));
    expect(find.text('53'), findsOneWidget);
  });

  testWidgets('카운트업은 시작 값에서 끝 값으로', (tester) async {
    await tester.pumpWidget(wrap(CountUp(from: 45, to: 53, style: AppText.title)));
    expect(find.text('45'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('53'), findsOneWidget);
  });

  testWidgets('버튼을 누르는 동안 0.98로 줄어든다', (tester) async {
    await tester.pumpWidget(wrap(Center(child: PrimaryButton(label: '확인', onPressed: () {}))));
    final g = await tester.startGesture(tester.getCenter(find.text('확인')));
    await tester.pumpAndSettle();
    expect(tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale, .98);
    await g.up();
    await tester.pumpAndSettle();
    expect(tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale, 1);
  });
}
