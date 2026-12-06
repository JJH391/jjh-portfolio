import 'package:flutter/material.dart';

import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../../widgets/avatar_tile.dart';
import '../../widgets/common.dart';
import '../../widgets/tab_page.dart';
import '../../models/format.dart';
import 'shop_sheet.dart';
import 'standings.dart';
import '../battle/battle_screens.dart';

/// H1 홈(SPEC H1, H1a, SPEC_UI 4-3). 1차에서는 상점 입고 카드가 없다(상점은 2차).
class HomeTab extends StatelessWidget {
  final ApiClient api;
  final VoidCallback onOpenSeason;
  final VoidCallback onRestart;
  const HomeTab({super.key, required this.api, required this.onOpenSeason, required this.onRestart});

  Future<(Map<String, dynamic>, List<dynamic>)> _load() async {
    final career = await api.get('/api/career') as Map<String, dynamic>;
    final todo = await api.get('/api/career/todo') as Map<String, dynamic>;
    return (career, todo['items'] as List);
  }

  @override
  Widget build(BuildContext context) {
    return LoadView<(Map<String, dynamic>, List<dynamic>)>(
      load: _load,
      builder: (context, data, reload) {
        final (career, todo) = data;
        final c = context.colors;
        return ListView(
          padding: const EdgeInsets.only(bottom: AppSpace.space6),
          children: [
            TabHeader(title: '벤치에서 NBA MVP까지', subtitle: '${career['stageLabel']} · ${career['seasonLabel']} 시즌'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.space5),
              child: Column(
                children: [
                  _PlayerCard(career: career),
                  const SizedBox(height: AppSpace.space3),
                  _TodoCard(items: todo, onOpenSeason: onOpenSeason, onOpenShop: () async {
                    if (await showShopSheet(context, api)) reload();
                  }),
                  StandingsCard(api: api),
                  BattleCard(api: api),
                  const SizedBox(height: AppSpace.space6),
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: c.g300),
                        foregroundColor: c.g700,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.radiusLg)),
                      ),
                      onPressed: () => _confirmRetire(context),
                      child: Text('지금 은퇴하기', style: AppText.button.copyWith(color: c.g700)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// 확인 시트(취소/확인). 실패하면 토스트(SPEC_UI 4-3).
  Future<void> _confirmRetire(BuildContext context) async {
    await showAppSheet<void>(
      context,
      builder: (sheet) => _RetireSheet(onConfirm: () async {
        try {
          await api.post('/api/career/retire');
        } on ApiException {
          if (sheet.mounted) Navigator.of(sheet).pop();
          if (context.mounted) showToast(context, '은퇴 처리에 실패했어요.', error: true);
          return;
        }
        onRestart();
      }),
    );
  }
}

class _PlayerCard extends StatelessWidget {
  final Map<String, dynamic> career;
  const _PlayerCard({required this.career});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final team = career['team'] as Map<String, dynamic>?;
    final totals = career['totals'] as Map<String, dynamic>;
    final delta = career['ovrDelta'] as int?;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AvatarTile(avatarId: career['avatarId'] as int, name: career['nickname'] as String, size: 72),
              const SizedBox(width: AppSpace.space4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${team?['name'] ?? '소속 없음'} · ${career['age']}세',
                        style: AppText.bodySm.copyWith(color: c.g600), overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Wrap(
                      spacing: AppSpace.space2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(career['nickname'] as String, style: AppText.title.copyWith(color: c.g900)),
                        PositionBadge(career['position'] as String),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text.rich(TextSpan(children: [
                      TextSpan(text: '종합 능력치 ', style: AppText.bodySm.copyWith(color: c.g600)),
                      TextSpan(text: '${career['ovr']}', style: AppText.body.copyWith(color: c.blue, fontWeight: FontWeight.w800)),
                      if (delta != null && delta != 0)
                        TextSpan(
                          text: '  지난 시즌보다 ${signed(delta)}',
                          style: AppText.bodySm.copyWith(color: delta > 0 ? c.red : c.blue, fontWeight: FontWeight.w700),
                        ),
                    ])),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.space4),
          Divider(height: 1, color: c.g100),
          const SizedBox(height: AppSpace.space4),
          Row(children: [
            _Stat('통산 경기', '${totals['games']}'),
            _Stat('득점', '${totals['points']}'),
            _Stat('어시스트', '${totals['assists']}'),
          ]),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  const _Stat(this.label, this.value);

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: AppText.bodySm.copyWith(color: context.colors.g600)),
          const SizedBox(height: 2),
          Text(value, style: AppText.numberXl.copyWith(color: context.colors.g900, fontSize: 20)),
        ]),
      );
}

/// 확인할 일(SPEC H1a). PATH·OFFER → 시즌 탭, FOCUS → 육성 변경 안내.
class _TodoCard extends StatelessWidget {
  final List<dynamic> items;
  final VoidCallback onOpenSeason;
  final VoidCallback onOpenShop;
  const _TodoCard({required this.items, required this.onOpenSeason, required this.onOpenShop});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.space3),
        child: Text('지금은 확인할 일이 없어요. 시즌 탭에서 다음 시즌을 시작해 보세요.',
            style: AppText.bodySm.copyWith(color: c.g600)),
      );
    }
    return AppCard(
      index: 1,
      padding: const EdgeInsets.fromLTRB(AppSpace.spaceCardX, AppSpace.space6, AppSpace.spaceCardX, AppSpace.space3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CardTitle('확인할 일'),
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) Divider(height: 1, color: c.g100),
            _TodoRow(item: items[i] as Map<String, dynamic>, onOpenSeason: onOpenSeason, onOpenShop: onOpenShop),
          ],
        ],
      ),
    );
  }
}

class _TodoRow extends StatelessWidget {
  final Map<String, dynamic> item;
  final VoidCallback onOpenSeason;
  final VoidCallback onOpenShop;
  const _TodoRow({required this.item, required this.onOpenSeason, required this.onOpenShop});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final type = item['type'] as String;
    final icon = switch (type) {
      'PATH' => Icons.alt_route_rounded,
      'OFFER' => Icons.mail_outline_rounded,
      'FOCUS' => Icons.trending_up_rounded,
      'TURNING_POINT' => Icons.auto_stories_rounded,
      'SHOP' => Icons.storefront_rounded,
      _ => Icons.info_outline_rounded,
    };
    return InkWell(
      onTap: () {
        if (type == 'FOCUS') {
          showToast(context, '집중 육성은 커리어 중 전환점에서 바꿀 수 있어요.');
        } else if (type == 'SHOP') {
          onOpenShop();
        } else {
          onOpenSeason(); // PATH·OFFER·TURNING_POINT: 시즌 탭(전환점 시트는 시즌 탭에서 자동으로 열림)
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.space3),
        child: Row(
          children: [
            CircleAvatar(radius: 22, backgroundColor: c.blue50, child: Icon(icon, color: c.blueInk, size: 22)),
            const SizedBox(width: AppSpace.space4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Flexible(
                      child: Text(item['title'] as String,
                          style: AppText.body.copyWith(color: c.g900, fontWeight: FontWeight.w700)),
                    ),
                    if (item['badge'] == true) ...[
                      const SizedBox(width: 6),
                      Semantics(label: '새 알림', child: CircleAvatar(radius: 4, backgroundColor: c.red)),
                    ],
                  ]),
                  if (item['subtitle'] != null)
                    Text(item['subtitle'] as String, style: AppText.bodySm.copyWith(color: c.g600)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: c.g400),
          ],
        ),
      ),
    );
  }
}

class _RetireSheet extends StatefulWidget {
  final Future<void> Function() onConfirm;
  const _RetireSheet({required this.onConfirm});

  @override
  State<_RetireSheet> createState() => _RetireSheetState();
}

class _RetireSheetState extends State<_RetireSheet> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.spaceSheetTop, AppSpace.space5, AppSpace.space6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('지금 은퇴할까요?', style: AppText.subtitle.copyWith(color: c.g900)),
            const SizedBox(height: AppSpace.space2),
            Text('은퇴하면 이 커리어는 더 진행할 수 없어요.', style: AppText.body.copyWith(color: c.g600)),
            const SizedBox(height: AppSpace.space6),
            Row(children: [
              Expanded(
                child: PrimaryButton(label: '취소', secondary: true, onPressed: _busy ? null : () => Navigator.of(context).pop()),
              ),
              const SizedBox(width: AppSpace.space3),
              Expanded(
                child: PrimaryButton(
                  label: '확인',
                  loading: _busy,
                  onPressed: () async {
                    setState(() => _busy = true);
                    await widget.onConfirm();
                    if (mounted) setState(() => _busy = false);
                  },
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
