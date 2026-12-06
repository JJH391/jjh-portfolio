import 'package:flutter/material.dart';

import '../../models/creation.dart';
import '../../models/format.dart';
import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/error_state.dart';
import '../../widgets/tab_page.dart';
import '../result/national_call_screen.dart';
import '../result/season_play_screen.dart';
import '../result/season_result_screen.dart';
import 'path_section.dart';
import 'pro_contract_card.dart';
import 'turning_point.dart';

/// T1 시즌 탭(SPEC T1, SPEC_UI 4-4). flowStage가 path·contract면 A) 다음 진로, ready면 B) 시즌 준비.
/// 1차에서는 국가대표 일정 카드가 없다(대표팀은 2차).
class SeasonTab extends StatefulWidget {
  final ApiClient api;
  final VoidCallback onRestart;
  const SeasonTab({super.key, required this.api, required this.onRestart});

  @override
  State<SeasonTab> createState() => _SeasonTabState();
}

class _SeasonTabState extends State<SeasonTab> {
  bool _busy = false;

  Future<(Map<String, dynamic>, Map<String, dynamic>)> _load() async {
    final career = await widget.api.get('/api/career') as Map<String, dynamic>;
    final prepare = await widget.api.get('/api/career/season/prepare') as Map<String, dynamic>;
    return (career, prepare);
  }

  /// 시즌 진행 연출 화면에서 요청 → 성공하면 flowStage에 맞는 화면(시즌 결과)으로(SPEC_UI 2-6, 4-4).
  /// 실패하면 버튼을 되살리고 3-1 문구. STATE_INVALID면 서버 상태대로 다시 연다.
  Future<void> _advance(Map<String, dynamic> next, bool pro, {Map<String, dynamic>? call, String nickname = ''}) async {
    if (_busy) return;
    setState(() => _busy = true);
    // 대표팀 소집(2차 5묶음, P26): 시즌을 보내기 전에 N1에서 합류/거절을 고른다. 닫으면 시즌을 보내지 않는다.
    if (call != null && call['decision'] == 'PENDING') {
      final join = await Navigator.of(context).push<bool>(MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => NationalCallScreen(call: call, nickname: nickname),
      ));
      if (!mounted) return;
      if (join == null) return setState(() => _busy = false);
      try {
        await widget.api.post('/api/career/national/decision', {'join': join});
      } catch (e) {
        if (!mounted) return;
        setState(() => _busy = false);
        return showToast(context, ErrorState.fromError(e, onRetry: () {}).title, error: true);
      }
      if (!mounted) return;
    }
    final team = (next['team'] as Map?)?['name'];
    final result = await Navigator.of(context).push<Object?>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => SeasonPlayScreen(
        api: widget.api,
        header: '${next['seasonLabel']} 시즌${team == null ? '' : ' · $team'}',
        pro: pro,
      ),
    ));
    if (!mounted) return;
    setState(() => _busy = false);
    if (result == true) return widget.onRestart();
    if (result is ApiException && result.code == 'STATE_INVALID') {
      showToast(context, '화면이 최신이 아니었어요. 새로 불러올게요.');
      return widget.onRestart();
    }
    showToast(context, ErrorState.fromError(result, onRetry: () {}).title, error: true);
  }

  @override
  Widget build(BuildContext context) {
    return LoadView<(Map<String, dynamic>, Map<String, dynamic>)>(
      load: _load,
      builder: (context, data, reload) {
        final (career, prepare) = data;
        final next = prepare['nextSeason'] as Map<String, dynamic>;
        final ready = career['flowStage'] == 'ready';
        final last = prepare['lastSeason'] as Map<String, dynamic>?;
        final pro = prepare['pro'] as Map<String, dynamic>?;
        final seasons = (prepare['seasons'] as List).cast<Map<String, dynamic>>();
        return Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: AppSpace.space5),
                children: [
                  TabHeader(title: '시즌', subtitle: '${career['stageLabel']} · ${ready ? '시즌 준비' : '다음 진로'}'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.space5),
                    child: Column(
                      children: [
                        if (!ready) ...[
                          // 전환점(2차 1묶음): 진로 단계에서만 고른다(P10, P19)
                          TurningPointSection(api: widget.api, nickname: career['nickname'] as String),
                          PathSection(api: widget.api, nickname: career['nickname'] as String, onDecided: reload),
                          const SizedBox(height: AppSpace.space3),
                        ],
                        if (last != null) ...[
                          _LastSeasonCard(season: last),
                          const SizedBox(height: AppSpace.space3),
                        ],
                        if (ready) ...[
                        AppCard(
                          index: 1,
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            CardTitle('${next['stageLabel']} 시즌'),
                            InfoRow('소속', (next['team'] as Map?)?['name'] as String? ?? '소속 없음'),
                            InfoRow('포지션', '${next['position']} ${positions[next['position']] ?? ''}'),
                            if (pro != null) ...[
                              InfoRow('리그', '${pro['league'] ?? '-'}'),
                              InfoRow('역할', roleLabel(pro['role'] as String?)),
                              InfoRow('연봉', formatWon(pro['wage'] as num?)),
                              InfoRow('남은 계약', pro['contractYearsLeft'] == null ? '-' : '${pro['contractYearsLeft']}년'),
                              InfoRow('병역', '${pro['military'] ?? '-'}'),
                            ],
                          ]),
                        ),
                        const SizedBox(height: AppSpace.space3),
                        if (pro != null) ...[
                          ProContractCard(api: widget.api, pro: pro, onChanged: reload, index: 2),
                          const SizedBox(height: AppSpace.space3),
                        ],
                        if ((prepare['nationalSchedule'] as List? ?? []).isNotEmpty) ...[
                          _NationalScheduleCard(
                            items: (prepare['nationalSchedule'] as List).cast<Map<String, dynamic>>(),
                            call: prepare['nationalCall'] as Map<String, dynamic>?,
                          ),
                          const SizedBox(height: AppSpace.space3),
                        ],
                        _AllSeasonsCard(api: widget.api, seasons: seasons),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (ready)
              BottomCta(
                child: PrimaryButton(
                  label: next['buttonLabel'] as String,
                  loading: _busy,
                  onPressed: () => _advance(next, pro != null,
                      call: prepare['nationalCall'] as Map<String, dynamic>?, nickname: career['nickname'] as String),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// 이전 시즌 요약: 시즌 · 팀, 평균 평점 큰 글씨, 종합 능력치 증감, 출전/득점/어시스트.
class _LastSeasonCard extends StatelessWidget {
  final Map<String, dynamic> season;
  const _LastSeasonCard({required this.season});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final delta = (season['ovrEnd'] as int) - (season['ovrStart'] as int);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${season['seasonLabel']} ${season['stageLabel']} · ${season['teamName']}',
              style: AppText.bodySm.copyWith(color: c.g600)),
          const SizedBox(height: AppSpace.space2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${season['avgRating']}', style: AppText.hero.copyWith(color: c.g900)),
              const SizedBox(width: AppSpace.space2),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('평균 평점', style: AppText.bodySm.copyWith(color: c.g600)),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(delta == 0 ? '종합 능력치 변화 없음' : '종합 능력치 ${signed(delta)}',
                    style: AppText.bodySm.copyWith(
                        color: delta > 0 ? c.red : (delta < 0 ? c.blue : c.g500), fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.space3),
          Text('${season['games']}경기 · ${season['points']}득점 · ${season['assists']}어시스트',
              style: AppText.body.copyWith(color: c.g800)),
        ],
      ),
    );
  }
}

/// 전체 시즌 목록(최근 순): 연도 · 팀 · 학년, 기록, 능력치 증감. 행을 누르면 그 시즌 결과를 다시 본다.
class _AllSeasonsCard extends StatelessWidget {
  final ApiClient api;
  final List<Map<String, dynamic>> seasons;
  const _AllSeasonsCard({required this.api, required this.seasons});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      index: 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CardTitle('전체 시즌'),
          if (seasons.isEmpty)
            Text('첫 시즌을 보내면 여기에 기록이 쌓여요.', style: AppText.bodySm.copyWith(color: c.g600))
          else
            for (final s in seasons)
              InkWell(
                borderRadius: BorderRadius.circular(AppRadius.radiusSm),
                onTap: s['seasonNo'] is! int
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => SeasonResultScreen(api: api, seasonNo: s['seasonNo'] as int))),
                child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.space3),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${s['seasonLabel']} · ${s['teamName']} · ${s['stageLabel']}',
                            style: AppText.body.copyWith(color: c.g900, fontWeight: FontWeight.w600)),
                        Text('${s['games']}경기 ${s['points']}득점 ${s['assists']}어시스트 · 평점 ${s['avgRating']}',
                            style: AppText.caption.copyWith(color: c.g600)),
                      ]),
                    ),
                    Builder(builder: (_) {
                      final d = (s['ovrEnd'] as int) - (s['ovrStart'] as int);
                      return Text(d == 0 ? '변화 없음' : signed(d),
                          style: AppText.bodySm.copyWith(
                              color: d > 0 ? c.red : (d < 0 ? c.blue : c.g500), fontWeight: FontWeight.w700));
                    }),
                    if (s['seasonNo'] is int) Icon(Icons.chevron_right_rounded, size: 20, color: c.g400),
                  ],
                ),
              ),
              ),
        ],
      ),
    );
  }
}

/// 국가대표 일정(SPEC T1 B, 부록 E): 예정 대회 이름·개최지·일정. 일정이 없으면 "세부 일정 미정".
class _NationalScheduleCard extends StatelessWidget {
  final List<Map<String, dynamic>> items;
  final Map<String, dynamic>? call;
  const _NationalScheduleCard({required this.items, required this.call});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      index: 3,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const CardTitle('국가대표 일정'),
        if (call != null)
          Container(
            margin: const EdgeInsets.only(bottom: AppSpace.space2),
            padding: const EdgeInsets.all(AppSpace.space3),
            decoration: BoxDecoration(color: c.blue50, borderRadius: BorderRadius.circular(AppRadius.radiusSm)),
            child: Text(
              call!['decision'] == 'PENDING'
                  ? '${call!['name']} 대표팀에 뽑혔어요. 시즌을 보내기 전에 합류 여부를 정해요.'
                  : call!['decision'] == 'JOINED' ? '${call!['name']}에 합류해요.' : '이번 대표팀 소집은 거절했어요.',
              style: AppText.bodySm.copyWith(color: c.blueInk),
            ),
          ),
        for (final e in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.space1),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${e['name']}', style: AppText.body.copyWith(color: c.g900)),
              Text([e['host'] ?? '개최지 미정', e['dates'] ?? '세부 일정 미정'].join(' · '),
                  style: AppText.caption.copyWith(color: c.g500)),
            ]),
          ),
      ]),
    );
  }
}
