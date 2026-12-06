import 'package:bench_mvp_app/screens/home/shop_sheet.dart';
import 'package:bench_mvp_app/theme/app_theme.dart';
import 'package:bench_mvp_app/widgets/art_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 상점 아이템 그림 자리: art/shop/{key}.png, 없으면 능력치 아이콘 + 가격대 색.
void main() {
  test('가격대 등급', () {
    expect(priceTier(500000), PriceTier.basic);
    expect(priceTier(10000000), PriceTier.premium);
    expect(priceTier(99999999), PriceTier.premium);
    expect(priceTier(250000000), PriceTier.rare);
    expect(priceTier(10000000000), PriceTier.legend);
    expect(tierLabel(PriceTier.rare), '희귀');
  });

  test('능력치별 아이콘(노화 방지 포함)', () {
    expect(itemIcon('SPEED'), Icons.directions_run_rounded);
    expect(itemIcon('DEFENSE'), Icons.shield_rounded);
    expect(itemIcon('AGING'), Icons.hourglass_bottom_rounded);
    expect(itemIcon('PHYSICAL'), Icons.height_rounded);
    expect(effectLabel('PHYSICAL'), '점프력 상승');
  });

  testWidgets('파일이 없으면 아이콘, 파일 이름은 shop/{key}', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: const Scaffold(
        body: Row(children: [
          ShopItemArt(itemKey: 'snapback', attr: 'SHOOTING', price: 500000),
          ShopItemArt(itemKey: 'private_jet', attr: 'SPEED', price: 120000000000, dim: true),
          ShopItemArt(itemKey: 'gene_lab', attr: 'AGING', price: 700000000000),
        ]),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();
    final names = tester.widgetList<ArtImage>(find.byType(ArtImage)).map((a) => a.name).toList();
    expect(names, ['shop/snapback', 'shop/private_jet', 'shop/gene_lab']);
    expect(find.byIcon(Icons.sports_basketball_rounded), findsOneWidget);
    expect(find.byIcon(Icons.directions_run_rounded), findsOneWidget);
    expect(find.byIcon(Icons.hourglass_bottom_rounded), findsOneWidget);
    expect(find.bySemanticsLabel('전설 상품'), findsNWidgets(2));
  });
}
