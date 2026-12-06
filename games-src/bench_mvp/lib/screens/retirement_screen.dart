import 'package:flutter/material.dart';

import '../models/creation.dart';
import '../models/format.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import '../widgets/celebration.dart';
import '../widgets/common.dart';
import '../widgets/tab_page.dart';
import 'create/create_flow.dart';
import 'retirement_story.dart';

/// Z2 은퇴 요약(SPEC Z2, api-spec 4-7). 1차 범위: 기간·시즌 수·은퇴 나이, 큰 이름, 통산 기록, 보유 자금·통산 수입,
/// 커리어 기록, 커리어 히스토리, "새 커리어 시작하기".
/// 2차 6묶음(P27): 처음 열 때 은퇴 스토리(Z1) 한 번, 다시 보기, 레전드·닮은 선수·트로피·개인상. 카드 이미지 저장(Z3)은 미구현.
class RetirementScreen extends StatelessWidget {
  final ApiClient api;
  /// 랭킹 "나의 기록"에서 과거 은퇴 커리어를 볼 때(P25). null이면 가장 최근 은퇴 커리어.
  final int? careerId;
  const RetirementScreen({super.key, required this.api, this.careerId});

  Future<Map<String, dynamic>> _load() async =>
      await api.get('/api/career/retirement${careerId == null ? '' : '?careerId=$careerId'}') as Map<String, dynamic>;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: MaxWidth(
          child: LoadView<Map<String, dynamic>>(
            load: _load,
            builder: (context, r, _) {
              final c = context.colors;
              // 직접 은퇴한 직후 처음 열면 스토리를 먼저 보여 준다(과거 커리어 보기는 제외)
              if (careerId == null) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (context.mounted) RetirementStory.showOnce(context, r);
                });
              }
              final pro = r['proTotals'] as Map<String, dynamic>;
              final history = (r['history'] as List).cast<Map<String, dynamic>>();
              final ratings = history.map((h) => h['avgRating']).whereType<num>().toList();
              final avg = ratings.isEmpty ? null : ratings.reduce((a, b) => a + b) / ratings.length;
              return Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.only(bottom: AppSpace.space5),
                      children: [
                        TabHeader(title: '커리어 요약', subtitle: '은퇴 · ${r['seasons']}시즌'),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpace.space5),
                          child: Column(children: [
                            // 번들 C: 카드 테두리 반짝임 + 등급 도착, S·A 등급이면 폭죽
                            Stack(children: [
                            ShineBorder(
                              radius: AppRadius.radiusCard,
                              color: c.gold,
                              child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(AppSpace.space6),
                              decoration: BoxDecoration(color: c.inkNavy, borderRadius: BorderRadius.circular(AppRadius.radiusCard)),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Builder(builder: (_) {
                                  final (letter, label) = careerGrade(r);
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: AppSpace.space3),
                                    child: GradeBadge(letter: letter, label: label),
                                  );
                                }),
                                Text('${r['period']} · ${r['seasons']}시즌 · ${r['retiredAge']}세 은퇴',
                                    style: AppText.bodySm.copyWith(color: c.g300)),
                                const SizedBox(height: AppSpace.space2),
                                Text(r['nickname'] as String, style: AppText.hero.copyWith(color: c.onBlue)),
                                Text('${r['position']} ${positions[r['position']] ?? ''} · No.${r['jerseyNumber']}',
                                    style: AppText.bodySm.copyWith(color: c.g300)),
                                const SizedBox(height: AppSpace.space5),
                                Text('프로 통산', style: AppText.caption.copyWith(color: c.g400)),
                                const SizedBox(height: AppSpace.space1),
                                Row(children: [
                                  _Big('경기', '${pro['games']}'),
                                  _Big('득점', '${pro['points']}'),
                                  _Big('어시스트', '${pro['assists']}'),
                                ]),
                                if (pro['games'] == 0) ...[
                                  const SizedBox(height: AppSpace.space2),
                                  Text('프로 무대에는 서지 못했어요', style: AppText.bodySm.copyWith(color: c.g300)),
                                ],
                              ]),
                            ),
                            ),
                            if (const {'S', 'A'}.contains(careerGrade(r).$1)) const Positioned.fill(child: Fireworks()),
                            ]),
                            const SizedBox(height: AppSpace.space3),
                            Row(children: [
                              Expanded(child: _Tile('보유 자금', formatWon(r['funds'] as num?))),
                              const SizedBox(width: AppSpace.space3),
                              Expanded(child: _Tile('통산 수입', formatWon(r['totalEarnings'] as num?))),
                            ]),
                            const SizedBox(height: AppSpace.space3),
                            PrimaryButton(
                              label: '커리어 요약 다시 보기',
                              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                                  fullscreenDialog: true, builder: (_) => RetirementStory(summary: r))),
                            ),
                            if (r['legend'] != null) ...[
                              const SizedBox(height: AppSpace.space3),
                              _LegendCard(legend: r['legend'] as Map<String, dynamic>),
                            ],
                            if (r['similarPlayer'] != null) ...[
                              const SizedBox(height: AppSpace.space3),
                              _SimilarCard(name: r['nickname'] as String, similar: r['similarPlayer'] as Map<String, dynamic>,
                                  nationality: '${r['nationality'] ?? ''}'),
                            ],
                            const SizedBox(height: AppSpace.space3),
                            _HonorsCard(trophies: (r['trophies'] as List? ?? []).cast<String>(),
                                awards: (r['awards'] as List? ?? []).cast<String>()),
                            const SizedBox(height: AppSpace.space3),
                            AppCard(
                              child: Column(children: [
                                const CardTitle('커리어 기록'),
                                InfoRow('등번호', '${r['jerseyNumber']}'),
                                InfoRow('최고 능력치', '${r['peakOvr']} · ${r['peakOvrYear']}'),
                                InfoRow('평균 평점', avg == null ? '-' : avg.toStringAsFixed(1)),
                                InfoRow('누적 수입', formatWon(r['totalEarnings'] as num?)),
                              ]),
                            ),
                            const SizedBox(height: AppSpace.space3),
                            AppCard(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                const CardTitle('커리어 히스토리'),
                                for (final h in history)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: AppSpace.space2),
                                    child: Row(children: [
                                      Expanded(
                                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                          Text('${h['seasonLabel']} · ${h['stageLabel'] ?? ''} · ${h['teamName']}',
                                              style: AppText.body.copyWith(color: c.g900, fontWeight: FontWeight.w600)),
                                          Text('${h['games']}경기 ${h['points']}득점 ${h['assists']}어시스트',
                                              style: AppText.caption.copyWith(color: c.g600)),
                                        ]),
                                      ),
                                      Text('평점 ${h['avgRating'] ?? '-'}',
                                          style: AppText.bodySm.copyWith(color: c.g800, fontWeight: FontWeight.w700)),
                                    ]),
                                  ),
                              ]),
                            ),
                          ]),
                        ),
                      ],
                    ),
                  ),
                  BottomCta(
                    child: PrimaryButton(
                      label: '새 커리어 시작하기',
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CreateFlow(api: api))),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Big extends StatelessWidget {
  final String label;
  final String value;
  const _Big(this.label, this.value);

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: AppText.caption.copyWith(color: context.colors.g300)),
          Text(value, style: AppText.numberXl.copyWith(color: context.colors.onBlue)),
        ]),
      );
}

class _Tile extends StatelessWidget {
  final String label;
  final String value;
  const _Tile(this.label, this.value);

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.all(AppSpace.space4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: AppText.caption.copyWith(color: context.colors.g600)),
          const SizedBox(height: AppSpace.space1),
          Text(value, style: AppText.subtitle.copyWith(color: context.colors.g900)),
        ]),
      );
}

class _LegendCard extends StatelessWidget {
  final Map<String, dynamic> legend;
  const _LegendCard({required this.legend});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      child: Row(children: [
        Icon(Icons.workspace_premium_rounded, color: c.gold, size: 36),
        const SizedBox(width: AppSpace.space3),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${legend['teamName']} 레전드', style: AppText.subtitle.copyWith(color: c.g900)),
            Text('${legend['seasons']}시즌을 함께했고 등번호 ${legend['jerseyNumber']}번이 영구결번됐어요',
                style: AppText.bodySm.copyWith(color: c.g700)),
          ]),
        ),
      ]),
    );
  }
}

class _SimilarCard extends StatelessWidget {
  final String name;
  final Map<String, dynamic> similar;
  final String nationality;
  const _SimilarCard({required this.name, required this.similar, required this.nationality});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final best = similar['best'] as Map<String, dynamic>;
    final same = (similar['sameCountry'] as List).cast<Map<String, dynamic>>();
    final pg = (similar['myPerGame'] as List).cast<num>();
    Widget chip(String t) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(color: c.g100, borderRadius: BorderRadius.circular(AppRadius.radiusXs)),
          child: Text(t, style: AppText.caption.copyWith(color: c.g700)),
        );
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CardTitle('$name 선수와 가장 닮은 선수'),
        Text('${best['name']}', style: AppText.title.copyWith(color: c.g900)),
        Text('${best['title']} · ${best['percent']}% 일치', style: AppText.bodySm.copyWith(color: c.blueInk, fontWeight: FontWeight.w600)),
        const SizedBox(height: AppSpace.space2),
        Text('${best['text']}', style: AppText.body.copyWith(color: c.g700)),
        const SizedBox(height: AppSpace.space3),
        Wrap(spacing: AppSpace.space2, runSpacing: AppSpace.space2, children: [
          chip('경기당 ${pg[0]}득점'), chip('${pg[1]}리바운드'), chip('${pg[2]}어시스트'),
        ]),
        if (same.isNotEmpty) ...[
          const SizedBox(height: AppSpace.space4),
          Text('같은 나라 출신 닮은 선수', style: AppText.caption.copyWith(color: c.g600)),
          for (final s in same)
            InfoRow('${s['name']} · ${s['title']}', '${s['percent']}%'),
        ],
        const SizedBox(height: AppSpace.space2),
        Text('닮은 선수는 모두 게임 속 가상 인물이에요.', style: AppText.caption.copyWith(color: c.g600)),
      ]),
    );
  }
}

class _HonorsCard extends StatelessWidget {
  final List<String> trophies;
  final List<String> awards;
  const _HonorsCard({required this.trophies, required this.awards});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CardTitle('트로피 ${trophies.length} · 개인상 ${awards.length}'),
        if (trophies.isEmpty && awards.isEmpty) Text('트로피와 개인상 기록이 없어요.', style: AppText.body.copyWith(color: c.g600)),
        for (final t in trophies) _row(context, Icons.emoji_events_rounded, t),
        for (final a in awards) _row(context, Icons.military_tech_rounded, a),
      ]),
    );
  }

  Widget _row(BuildContext context, IconData icon, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.space1),
        child: Row(children: [
          Icon(icon, color: context.colors.gold, size: 20),
          const SizedBox(width: AppSpace.space2),
          Expanded(child: Text(text, style: AppText.body.copyWith(color: context.colors.g800))),
        ]),
      );
}
