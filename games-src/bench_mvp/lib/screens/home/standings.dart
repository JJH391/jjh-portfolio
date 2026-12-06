import 'package:flutter/material.dart';

import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/tab_page.dart';

/// 번들 B: 홈 "리그 순위" 카드. 지난 시즌 리그 순위 위 3팀 + 우리 팀. 순위가 없으면(첫 시즌 전 등) 숨긴다.
class StandingsCard extends StatelessWidget {
  final ApiClient api;
  const StandingsCard({super.key, required this.api});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<dynamic>(
      future: api.get('/api/career/standings'),
      builder: (context, snap) {
        if (snap.hasError) return const SizedBox.shrink();
        if (!snap.hasData) return const SkeletonBox(height: 160);
        final t = snap.data as Map<String, dynamic>;
        final rows = (t['rows'] as List).cast<Map<String, dynamic>>();
        final mineIndex = rows.indexWhere((r) => r['mine'] == true);
        final shown = [
          for (var i = 0; i < rows.length; i++)
            if (i < 3 || i == mineIndex) rows[i],
        ];
        final c = context.colors;
        return Padding(
          padding: const EdgeInsets.only(top: AppSpace.space3),
          child: AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              CardTitle('리그 순위',
                  trailing: TextButton(
                    onPressed: () => Navigator.of(context)
                        .push(MaterialPageRoute(builder: (_) => StandingsScreen(api: api, seasonNo: t['seasonNo'] as int))),
                    child: const Text('전체 순위'),
                  )),
              Text('${t['seasonLabel']} 시즌 · ${t['competitionName']}', style: AppText.caption.copyWith(color: c.g600)),
              const SizedBox(height: AppSpace.space2),
              for (final (i, r) in shown.indexed) ...[
                if (i == 3 && (r['rank'] as int) > 4)
                  Text('⋯', textAlign: TextAlign.center, style: AppText.caption.copyWith(color: c.g500)),
                StandingRow(row: r),
              ],
            ]),
          ),
        );
      },
    );
  }
}

class StandingRow extends StatelessWidget {
  final Map<String, dynamic> row;
  final bool playoff;
  const StandingRow({super.key, required this.row, this.playoff = false});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final mine = row['mine'] == true;
    final w = row['wins'] as int, l = row['losses'] as int;
    final pct = w + l == 0 ? '-' : (w / (w + l)).toStringAsFixed(3).replaceFirst('0.', '.');
    return Container(
      margin: const EdgeInsets.only(top: 2),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.space2, vertical: AppSpace.space2),
      decoration: BoxDecoration(color: mine ? c.blue50 : null, borderRadius: BorderRadius.circular(AppRadius.radiusSm)),
      child: Row(children: [
        SizedBox(
          width: 28,
          child: Text('${row['rank']}',
              style: AppText.body.copyWith(color: playoff ? c.blueInk : c.g700, fontWeight: FontWeight.w700)),
        ),
        Expanded(
          child: Text('${row['teamName']}${mine ? ' (우리 팀)' : ''}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.body.copyWith(color: c.g900, fontWeight: mine ? FontWeight.w700 : FontWeight.w400)),
        ),
        Text('$w승 $l패', style: AppText.bodySm.copyWith(color: c.g700)),
        SizedBox(width: 52, child: Text(pct, textAlign: TextAlign.right, style: AppText.caption.copyWith(color: c.g500))),
      ]),
    );
  }
}

/// 리그 전체 순위 화면.
class StandingsScreen extends StatelessWidget {
  final ApiClient api;
  final int? seasonNo;
  const StandingsScreen({super.key, required this.api, this.seasonNo});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      body: SafeArea(
        child: MaxWidth(
          child: LoadView<Map<String, dynamic>>(
            load: () async =>
                await api.get('/api/career/standings${seasonNo == null ? '' : '?seasonNo=$seasonNo'}') as Map<String, dynamic>,
            builder: (context, t, reload) {
              final rows = (t['rows'] as List).cast<Map<String, dynamic>>();
              final po = (t['playoffTeams'] as int?) ?? 0;
              return ListView(
                padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.space2, AppSpace.space5, AppSpace.space6),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.chevron_left_rounded),
                      label: const Text('돌아가기'),
                    ),
                  ),
                  Text('${t['competitionName']}', style: AppText.title.copyWith(color: c.g900)),
                  const SizedBox(height: AppSpace.space1),
                  Text('${t['seasonLabel']} 시즌 · ${t['teamCount']}팀 · 팀당 ${t['games']}경기',
                      style: AppText.caption.copyWith(color: c.g600)),
                  const SizedBox(height: AppSpace.space3),
                  AppCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      for (final r in rows) StandingRow(row: r, playoff: po > 0 && (r['rank'] as int) <= po),
                    ]),
                  ),
                  const SizedBox(height: AppSpace.space3),
                  if (po > 0) Text('파란 순위는 플레이오프 진출권($po위까지)이에요.', style: AppText.caption.copyWith(color: c.g600)),
                  Text('우리 팀 순위는 시즌 기록 그대로이고, 다른 팀의 승패는 시즌마다 정해진 값으로 만든 가상 기록이에요.',
                      style: AppText.caption.copyWith(color: c.g500)),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
