import 'package:flutter/material.dart';

import '../../models/creation.dart';
import '../../models/format.dart';
import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/tab_page.dart';
import 'shop_sheet.dart';

/// P1 선수 탭(SPEC P1, SPEC_UI 4-9). 증가분은 지난 시즌 대비, 첫 시즌 전에는 숨긴다.
class PlayerTab extends StatelessWidget {
  final ApiClient api;
  const PlayerTab({super.key, required this.api});

  Future<(Map<String, dynamic>, Map<String, dynamic>)> _load() async {
    final career = await api.get('/api/career') as Map<String, dynamic>;
    final player = await api.get('/api/career/player') as Map<String, dynamic>;
    return (career, player);
  }

  @override
  Widget build(BuildContext context) {
    return LoadView<(Map<String, dynamic>, Map<String, dynamic>)>(
      load: _load,
      builder: (context, data, reload) {
        final (career, player) = data;
        final c = context.colors;
        final profile = player['profile'] as Map<String, dynamic>;
        final attrs = (player['attributes'] as List).cast<Map<String, dynamic>>();
        final firstSeason = career['ovrDelta'] == null;
        final focus = (player['trainingTargets'] as List).map((t) => attributeLabels[(t as String).toLowerCase()] ?? t).join(', ');
        final offHand = player['offHand'] as Map<String, dynamic>?;
        final injury = profile['injury'];
        return ListView(
          padding: const EdgeInsets.only(bottom: AppSpace.space6),
          children: [
            TabHeader(
              title: '선수',
              subtitle: '${career['nickname']} · ${career['position']}',
              // 상점 열기(SPEC O1, 시안 P1 우상단 "상점")
              trailing: TextButton(
                onPressed: () async {
                  if (await showShopSheet(context, api)) reload();
                },
                child: Text('상점', style: AppText.body.copyWith(color: c.g700, fontWeight: FontWeight.w600)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.space5),
              child: Column(
                children: [
                  AppCard(

                    index: 0,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text((profile['team'] as Map?)?['name'] as String? ?? '소속 없음',
                            style: AppText.bodySm.copyWith(color: c.g600)),
                        const SizedBox(height: 2),
                        Wrap(
                          spacing: AppSpace.space2,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(career['nickname'] as String, style: AppText.title.copyWith(color: c.g900)),
                            PositionBadge(career['position'] as String),
                          ],
                        ),
                        Text('${profile['styleName']} · ${handLabels[profile['hand']] ?? profile['hand']} · ${career['age']}세',
                            style: AppText.bodySm.copyWith(color: c.g600)),
                        const SizedBox(height: AppSpace.space4),
                        Row(children: [
                          _Mini('종합 능력치', '${player['ovr']}'),
                          _Mini('집중 육성', focus.isEmpty ? '-' : focus),
                          _Mini('나이', '${career['age']}세'),
                        ]),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpace.space3),
                  AppCard(

                    index: 1,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CardTitle('능력치',
                            trailing: Text('파란색은 집중 육성', style: AppText.caption.copyWith(color: c.g500))),
                        for (final (i, a) in attrs.indexed)
                          _AttrRow(
                            index: i,
                            label: attributeLabels[(a['attribute'] as String).toLowerCase()] ?? a['attribute'] as String,
                            value: a['value'] as int,
                            delta: firstSeason ? null : a['delta'] as int?,
                            focus: a['focus'] == true,
                          ),
                      ],
                    ),
                  ),
                  if (offHand != null) ...[
                    const SizedBox(height: AppSpace.space3),
                    AppCard(

                      index: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const CardTitle('약손 훈련'),
                          Text('${profile['hand'] == 'LEFT' ? '오른손' : '왼손'} 숙련도가 오르면 양손을 쓸 수 있어요',
                              style: AppText.bodySm.copyWith(color: c.g600)),
                          const SizedBox(height: AppSpace.space3),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: LinearProgressIndicator(
                              value: ((offHand['progress'] as num?) ?? 0).toDouble().clamp(0, 1),
                              minHeight: 6,
                              backgroundColor: c.g100,
                              color: c.g400,
                              semanticsLabel: '약손 숙련도',
                            ),
                          ),
                          const SizedBox(height: AppSpace.space2),
                          Text('${offHand['label']}', style: AppText.body.copyWith(color: c.g800, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpace.space3),
                  AppCard(

                    index: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const CardTitle('선수 정보'),
                        InfoRow('소속', (profile['team'] as Map?)?['name'] as String? ?? '소속 없음'),
                        InfoRow('단계', '${profile['stageLabel']}'),
                        InfoRow('등번호 · 주손', '${profile['jerseyNumber']} · ${handLabels[profile['hand']] ?? profile['hand']}'),
                        InfoRow('연봉', formatWon(profile['wage'] as num?)),
                        InfoRow('추정 가치', formatWon(profile['marketValue'] as num?)),
                        InfoRow('병역', '${profile['military'] ?? '-'}'),
                        InfoRow('컨디션', '${profile['condition'] ?? '-'}'),
                        InfoRow('부상', injury == null ? '없음' : '${injury is Map ? injury['label'] ?? injury['type'] : injury}'),
                      ],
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
}

class _Mini extends StatelessWidget {
  final String label;
  final String value;
  const _Mini(this.label, this.value);

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: AppText.caption.copyWith(color: context.colors.g600)),
          const SizedBox(height: 2),
          Text(value,
              style: AppText.body.copyWith(color: context.colors.g900, fontWeight: FontWeight.w700),
              // 글자 크기 1.3배에서 "스피드, 점프력"이 잘리지 않게 두 줄까지(2026-11-12 에뮬레이터)
              maxLines: 2,
              overflow: TextOverflow.ellipsis),
        ]),
      );
}

/// 능력치 막대 + 값 + 빨간 작은 증가분(하락은 파랑, 0이면 숨김).
class _AttrRow extends StatelessWidget {
  final String label;
  final int value;
  final int? delta;
  final bool focus;
  final int index;
  const _AttrRow({required this.label, required this.value, required this.delta, required this.focus, this.index = 0});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final d = delta;
    return Row(
      children: [
        Expanded(child: StatBar(label: label, value: value, highlight: focus, index: index)),
        SizedBox(
          width: 32,
          child: d == null || d == 0
              ? null
              : Text(signed(d),
                  textAlign: TextAlign.right,
                  style: AppText.caption.copyWith(color: d > 0 ? c.red : c.blue, fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }
}
