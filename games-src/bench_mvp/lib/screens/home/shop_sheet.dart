import 'package:flutter/material.dart';

import '../../models/format.dart';
import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../../widgets/art_image.dart';
import '../../widgets/common.dart';
import '../../widgets/tab_page.dart';

/// O1 상점 시트(SPEC O1, SPEC_UI 4-8, api-spec 9-3). 산 게 있으면 true를 돌려준다(부르는 쪽이 새로고침).
Future<bool> showShopSheet(BuildContext context, ApiClient api) async {
  final bought = await showAppSheet<bool>(context, builder: (_) => _ShopSheet(api: api));
  return bought == true;
}

const _attrLabels = {
  'SPEED': '스피드',
  'SHOOTING': '슈팅',
  'PASSING': '패스',
  'DRIBBLING': '드리블',
  'DEFENSE': '수비',
  'PHYSICAL': '점프력',
};

String effectLabel(String attr) => attr == 'AGING' ? '노화 방지' : '${_attrLabels[attr] ?? attr} 상승';

IconData itemIcon(String attr) => switch (attr) {
      'SPEED' => Icons.directions_run_rounded,
      'SHOOTING' => Icons.sports_basketball_rounded,
      'PASSING' => Icons.swap_horiz_rounded,
      'DRIBBLING' => Icons.gesture_rounded,
      'DEFENSE' => Icons.shield_rounded,
      'PHYSICAL' => Icons.height_rounded,
      'AGING' => Icons.hourglass_bottom_rounded,
      _ => Icons.shopping_bag_rounded,
    };

/// 가격대 등급(아이콘 바탕색·이름). 1천만 원 미만 일반, 1억 미만 고급, 100억 미만 희귀, 그 이상 전설.
enum PriceTier { basic, premium, rare, legend }

PriceTier priceTier(num price) => price < 10000000
    ? PriceTier.basic
    : price < 100000000
        ? PriceTier.premium
        : price < 10000000000
            ? PriceTier.rare
            : PriceTier.legend;

String tierLabel(PriceTier t) => switch (t) {
      PriceTier.basic => '일반',
      PriceTier.premium => '고급',
      PriceTier.rare => '희귀',
      PriceTier.legend => '전설',
    };

/// 상점 아이템 그림 자리: `art/shop/{아이템 key}.png`가 있으면 그림, 없으면 능력치 아이콘을 가격대 색 바탕에 그린다.
/// 색은 테마 토큰만 쓴다(일반 회색, 고급 파랑, 희귀 금색, 전설 남색+금색).
class ShopItemArt extends StatelessWidget {
  final String itemKey;
  final String attr;
  final num price;
  final bool dim;
  final double size;
  const ShopItemArt({super.key, required this.itemKey, required this.attr, required this.price, this.dim = false, this.size = 56});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tier = priceTier(price);
    final (bg, fg) = switch (tier) {
      PriceTier.basic => (c.g100, c.g700),
      PriceTier.premium => (c.blue50, c.blue),
      PriceTier.rare => (c.gold50, c.gold),
      PriceTier.legend => (c.inkNavy, c.gold),
    };
    final icon = Center(child: Icon(itemIcon(attr), size: size * .5, color: fg));
    return Opacity(
      opacity: dim ? .45 : 1,
      child: Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppRadius.radiusSm),
          border: tier == PriceTier.legend ? Border.all(color: c.gold, width: 1.5) : null,
        ),
        child: ArtImage('shop/$itemKey', semanticLabel: '${tierLabel(tier)} 상품', fallback: icon),
      ),
    );
  }
}

class _ShopSheet extends StatefulWidget {
  final ApiClient api;
  const _ShopSheet({required this.api});

  @override
  State<_ShopSheet> createState() => _ShopSheetState();
}

class _ShopSheetState extends State<_ShopSheet> {
  int _reload = 0;
  bool _bought = false;

  Future<Map<String, dynamic>> _load() async => await widget.api.get('/api/career/shop') as Map<String, dynamic>;

  /// 구매 확인 시트(가격과 효과를 보여 준 뒤 확인, SPEC_UI 2-2) → 구매.
  Future<void> _tryBuy(Map<String, dynamic> shop, Map<String, dynamic> item) async {
    if (shop['purchasedThisSeason'] != null) {
      return showToast(context, '이번 시즌에는 이미 하나를 샀어요.', error: true);
    }
    if (item['affordable'] != true) return showToast(context, '보유 자금이 부족해요.', error: true);
    final ok = await showAppSheet<bool>(context, builder: (_) => _ConfirmBuy(item: item));
    if (ok != true || !mounted) return;
    try {
      final r = await widget.api.post('/api/career/shop/buy', {'itemKey': item['itemKey']}) as Map<String, dynamic>;
      if (!mounted) return;
      _bought = true;
      final attr = r['effectAttr'] as String;
      showToast(context, attr == 'AGING' ? '구매했어요. 노화가 느려져요.' : '구매했어요. ${withJosa(_attrLabels[attr] ?? attr, '가', '이')} 올랐어요.');
    } on ApiException catch (e) {
      if (!mounted) return;
      showToast(context, switch (e.code) {
        'SHOP_CLOSED' => '지금은 상점이 닫혀 있어요. 시즌이 끝나면 열려요.',
        'SHOP_LIMIT' => '이번 시즌에는 이미 하나를 샀어요.',
        'FUNDS_LOW' => '보유 자금이 부족해요.',
        'ALREADY_OWNED' => '이미 가지고 있는 상품이에요.',
        ApiException.network => '인터넷에 연결되지 않았어요',
        _ => '일시적인 문제가 생겼어요',
      }, error: true);
    }
    if (mounted) setState(() => _reload++);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_bought);
      },
      child: SafeArea(
        top: false,
        child: LoadView<Map<String, dynamic>>(
          key: ValueKey(_reload),
          load: _load,
          builder: (context, shop, _) {
            final items = (shop['items'] as List).cast<Map<String, dynamic>>();
            final open = shop['open'] == true;
            final limited = shop['purchasedThisSeason'] != null;
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.spaceSheetTop, AppSpace.space3, AppSpace.space6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: Text('상점', style: AppText.title.copyWith(color: c.g900))),
                  Text.rich(TextSpan(children: [
                    TextSpan(text: '보유 자금 ', style: AppText.bodySm.copyWith(color: c.g600)),
                    TextSpan(text: formatWon(shop['funds'] as num?),
                        style: AppText.bodySm.copyWith(color: c.g900, fontWeight: FontWeight.w700)),
                  ])),
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: IconButton(
                      tooltip: '닫기',
                      icon: Icon(Icons.close_rounded, color: c.g600),
                      onPressed: () => Navigator.of(context).pop(_bought),
                    ),
                  ),
                ]),
                Padding(
                  padding: const EdgeInsets.only(right: AppSpace.space2),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const SizedBox(height: AppSpace.space4),
                    if (!open)
                      const EmptyState(icon: Icons.storefront_outlined, message: '지금은 상점이 닫혀 있어요. 시즌이 끝나면 열려요.')
                    else if (items.isEmpty)
                      const EmptyState(icon: Icons.inventory_2_outlined, message: '더 살 수 있는 물건이 없어요.')
                    else ...[
                      Text('이번 시즌 입고', style: AppText.subtitle.copyWith(color: c.g900)),
                      Text(limited ? '이번 시즌에는 이미 하나를 샀어요.' : '하나를 골라 보세요',
                          style: AppText.bodySm.copyWith(color: limited ? c.red : c.g600)),
                      const SizedBox(height: AppSpace.space3),
                      for (final (i, item) in items.indexed) ...[
                        if (i > 0) Divider(height: 1, color: c.g100),
                        _ItemRow(
                          item: item,
                          dim: limited || item['affordable'] != true,
                          owned: limited && (shop['purchasedThisSeason'] as Map)['itemKey'] == item['itemKey'],
                          onTap: () => _tryBuy(shop, item),
                        ),
                      ],
                      const SizedBox(height: AppSpace.space4),
                      Text('한 시즌에 하나만 살 수 있고, 다음 시즌에 새 상품 3개가 들어와요. '
                          '물건마다 오르는 능력치가 정해져 있고, 비싸면 더 많이 올라요.',
                          style: AppText.caption.copyWith(color: c.g500)),
                    ],
                  ]),
                ),
              ]),
            );
          },
        ),
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  final Map<String, dynamic> item;
  final bool dim;
  final bool owned;
  final VoidCallback onTap;
  const _ItemRow({required this.item, required this.dim, required this.owned, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final attr = item['effectAttr'] as String;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.space3),
        child: Row(children: [
          ShopItemArt(
            itemKey: item['itemKey'] as String,
            attr: attr,
            price: (item['price'] as num?) ?? 0,
            dim: dim && !owned,
          ),
          const SizedBox(width: AppSpace.space3),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item['name'] as String,
                  style: AppText.body.copyWith(color: dim && !owned ? c.g500 : c.g900, fontWeight: FontWeight.w700)),
              Text(owned ? '이번 시즌에 샀어요' : '${tierLabel(priceTier((item['price'] as num?) ?? 0))} · ${effectLabel(attr)}',
                  style: AppText.bodySm.copyWith(color: c.g600)),
            ]),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.space3, vertical: AppSpace.space2),
            decoration: BoxDecoration(color: dim ? c.g100 : c.blue, borderRadius: BorderRadius.circular(AppRadius.radiusSm)),
            child: Text(formatWon(item['price'] as num?),
                style: AppText.bodySm.copyWith(color: dim ? c.g500 : c.onBlue, fontWeight: FontWeight.w700)),
          ),
        ]),
      ),
    );
  }
}

/// 구매 확인: 상품 이름, 오르는 능력치, 가격, "구매하기"/"취소"(SPEC_UI 4-8).
class _ConfirmBuy extends StatelessWidget {
  final Map<String, dynamic> item;
  const _ConfirmBuy({required this.item});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final attr = item['effectAttr'] as String;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.spaceSheetTop, AppSpace.space5, AppSpace.space6),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${withJosa(item['name'] as String, '를', '을')} 살까요?', style: AppText.subtitle.copyWith(color: c.g900)),
          const SizedBox(height: AppSpace.space3),
          InfoRow('효과', attr == 'AGING' ? '노화 방지 ${item['effectValue']}' : '${_attrLabels[attr]} +${item['effectValue']}'),
          InfoRow('가격', formatWon(item['price'] as num?)),
          const SizedBox(height: AppSpace.space5),
          Row(children: [
            Expanded(child: PrimaryButton(label: '취소', secondary: true, onPressed: () => Navigator.of(context).pop(false))),
            const SizedBox(width: AppSpace.space3),
            Expanded(child: PrimaryButton(label: '구매하기', onPressed: () => Navigator.of(context).pop(true))),
          ]),
        ]),
      ),
    );
  }
}
