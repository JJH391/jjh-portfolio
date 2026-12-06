import 'package:bench_mvp_app/theme/app_theme.dart';
import 'package:bench_mvp_app/widgets/signature_pad.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('스크롤 안의 서명 칸: 위아래로 그어도 시트가 아니라 서명이 그려진다', (tester) async {
    final controller = SignatureController();
    final scroll = ScrollController();
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Scaffold(
        body: ListView(controller: scroll, children: [
          const SizedBox(height: 300),
          SignaturePad(controller: controller),
          const SizedBox(height: 1200),
        ]),
      ),
    ));
    final center = tester.getCenter(find.byType(SignaturePad));
    final g = await tester.startGesture(center);
    for (var i = 0; i < 6; i++) {
      await g.moveBy(const Offset(0, 12));
      await tester.pump();
    }
    await g.up();
    await tester.pump();
    expect(scroll.offset, 0);
    expect(controller.strokes, hasLength(1));
    expect(controller.strokes.first.length, greaterThan(3));
  });
}
