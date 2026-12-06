import 'package:flutter/material.dart';

import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/tab_page.dart';

/// K1 기록 탭(SPEC K1, 부록 D-3, api-spec 11장). 트로피 카드, 우승/개인상 탭과 대회 필터 칩,
/// "기록 보기"의 팀·시즌·대회 필터와 합계. 필터와 합계는 서버가 준 대회별 행으로 앱이 계산한다.
class RecordTab extends StatelessWidget {
  final ApiClient api;
  const RecordTab({super.key, required this.api});

  @override
  Widget build(BuildContext context) => LoadView<Map<String, dynamic>>(
        load: () async => await api.get('/api/career/records') as Map<String, dynamic>,
        builder: (context, data, _) => RecordBody(data: data),
      );
}

class RecordBody extends StatefulWidget {
  final Map<String, dynamic> data;
  const RecordBody({super.key, required this.data});

  @override
  State<RecordBody> createState() => _RecordBodyState();
}

class _RecordBodyState extends State<RecordBody> {
  bool _awardsTab = false;
  String? _chip; // 대회 칩(우승 탭) — null이면 전체
  String? _team;
  int? _season;
  String? _comp;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final d = widget.data;
    final trophies = (d['trophies'] as List).cast<Map<String, dynamic>>();
    final awards = (d['awards'] as List).cast<Map<String, dynamic>>();
    final rows = (d['rows'] as List).cast<Map<String, dynamic>>();
    final honors = _awardsTab ? awards : trophies;
    final chips = {for (final h in trophies) if (h['competitionKey'] != null) h['competitionKey'] as String: h['name'] as String};
    final shown = _awardsTab || _chip == null ? honors : honors.where((h) => h['competitionKey'] == _chip).toList();

    final teams = <String, String>{for (final r in rows) r['teamId'] as String: r['teamName'] as String};
    final seasons = <int, String>{for (final r in rows) r['seasonNo'] as int: r['seasonLabel'] as String};
    final comps = <String, String>{for (final r in rows) r['competitionKey'] as String: r['competitionName'] as String};
    final filtered = rows.where((r) =>
        (_team == null || r['teamId'] == _team) &&
        (_season == null || r['seasonNo'] == _season) &&
        (_comp == null || r['competitionKey'] == _comp)).toList();
    final games = filtered.fold<int>(0, (s, r) => s + (r['games'] as int));
    int sum(String k) => filtered.fold<int>(0, (s, r) => s + (r[k] as int));
    double ratingSum = 0;
    int ratedGames = 0;
    for (final r in filtered) {
      final v = r['avgRating'] as num?;
      if (v != null && (r['games'] as int) > 0) {
        ratingSum += v * (r['games'] as int);
        ratedGames += r['games'] as int;
      }
    }
    final compCount = filtered.map((r) => r['competitionKey']).toSet().length;

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpace.space6),
      children: [
        const TabHeader(title: '기록'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.space5),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AppCard(
              child: Row(children: [
                Icon(Icons.emoji_events_rounded, color: c.gold, size: 32),
                const SizedBox(width: AppSpace.space3),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('지금까지 모은 트로피', style: AppText.caption.copyWith(color: c.g500)),
                    Text('우승 ${d['trophyCount']}회 · 개인상 ${d['awardCount']}회',
                        style: AppText.subtitle.copyWith(color: c.g900)),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: AppSpace.space3),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(value: false, label: Text('우승 ${trophies.length}')),
                ButtonSegment(value: true, label: Text('개인상 ${awards.length}')),
              ],
              selected: {_awardsTab},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() {
                _awardsTab = v.first;
                _chip = null;
              }),
            ),
            if (!_awardsTab && chips.isNotEmpty) ...[
              const SizedBox(height: AppSpace.space2),
              Wrap(spacing: AppSpace.space2, children: [
                ChoiceChip(label: const Text('전체'), selected: _chip == null, onSelected: (_) => setState(() => _chip = null)),
                for (final e in chips.entries)
                  ChoiceChip(label: Text(e.value.replaceAll(' 우승', '')), selected: _chip == e.key,
                      onSelected: (_) => setState(() => _chip = e.key)),
              ]),
            ],
            const SizedBox(height: AppSpace.space2),
            if (shown.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.space5),
                child: EmptyState(icon: Icons.emoji_events_outlined, art: 'empty_trophy',
                    message: _awardsTab ? '아직 개인상 기록이 없어요.' : '아직 우승 기록이 없어요.'),
              )
            else
              for (final h in shown)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(_awardsTab ? Icons.military_tech_rounded : Icons.emoji_events_rounded, color: c.gold),
                  title: Text('${h['name']}', style: AppText.body.copyWith(color: c.g900, fontWeight: FontWeight.w600)),
                  subtitle: Text([h['seasonLabel'], if (h['detail'] != null) h['detail']].join(' · '),
                      style: AppText.caption.copyWith(color: c.g500)),
                ),
            const SizedBox(height: AppSpace.space3),
            AppCard(
              index: 1,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const CardTitle('기록 보기'),
                _Filter<String>(label: '팀', allLabel: '모든 팀', value: _team, options: teams,
                    onChanged: (v) => setState(() => _team = v)),
                _Filter<int>(label: '시즌', allLabel: '커리어 통산', value: _season, options: seasons,
                    onChanged: (v) => setState(() => _season = v)),
                _Filter<String>(label: '대회', allLabel: '전체 대회', value: _comp, options: comps,
                    onChanged: (v) => setState(() => _comp = v)),
                const SizedBox(height: AppSpace.space3),
                if (filtered.isEmpty)
                  Text(rows.isEmpty ? '시즌을 보내면 기록이 쌓여요.' : '이 조건의 기록이 없어요.',
                      style: AppText.body.copyWith(color: c.g500))
                else ...[
                  Text('${_season == null ? '커리어 통산' : seasons[_season]} · $compCount개 대회 합계',
                      style: AppText.caption.copyWith(color: c.g500)),
                  const SizedBox(height: AppSpace.space2),
                  InfoRow('경기', '$games'),
                  InfoRow('득점', '${sum('points')}'),
                  InfoRow('리바운드', '${sum('rebounds')}'),
                  InfoRow('어시스트', '${sum('assists')}'),
                  InfoRow('평점', ratedGames == 0 ? '-' : (ratingSum / ratedGames).toStringAsFixed(2)),
                ],
              ]),
            ),
          ]),
        ),
      ],
    );
  }
}

class _Filter<T> extends StatelessWidget {
  final String label;
  final String allLabel;
  final T? value;
  final Map<T, String> options;
  final ValueChanged<T?> onChanged;
  const _Filter({required this.label, required this.allLabel, required this.value, required this.options, required this.onChanged});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.space2),
        child: DropdownButtonFormField<T?>(
          initialValue: value,
          isExpanded: true,
          decoration: InputDecoration(labelText: label),
          items: [
            DropdownMenuItem<T?>(value: null, child: Text(allLabel)),
            for (final e in options.entries) DropdownMenuItem<T?>(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: onChanged,
        ),
      );
}
