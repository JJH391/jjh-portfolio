import 'package:flutter/material.dart';

import '../../models/creation.dart';
import '../../models/format.dart';
import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../../theme/motion.dart';
import '../../widgets/celebration.dart';
import '../../widgets/common.dart';
import '../../widgets/tab_page.dart';
import '../start_gate.dart';

/// R1 시즌 결과 풀스크린(SPEC R1, SPEC_UI 4-7). 뒤로가기로 건너뛸 수 없고 "확인"(ack)으로만 넘어간다.
/// 1차에는 수상·우승 축하 연출이 없다(시상은 2차).
class SeasonResultScreen extends StatefulWidget {
  final ApiClient api;

  /// 지정하면 지난 시즌 다시 보기(시즌 탭 "전체 시즌" 행): 뒤로 가기·닫기만 있고 확인(ack)을 보내지 않는다.
  final int? seasonNo;
  const SeasonResultScreen({super.key, required this.api, this.seasonNo});

  @override
  State<SeasonResultScreen> createState() => _SeasonResultScreenState();
}

class _SeasonResultScreenState extends State<SeasonResultScreen> {
  bool _busy = false;
  bool _skip = false;
  bool _nationalDone = false;
  late final Future<Map<String, dynamic>?> _reactions = _loadReactions();

  /// 번들 B: 이번 시즌 반응(기사·댓글). 실패해도 결과 화면은 그대로 보여 준다.
  Future<Map<String, dynamic>?> _loadReactions() async {
    try {
      final q = _review ? '?seasonNo=${widget.seasonNo}' : '';
      return await widget.api.get('/api/career/reactions$q') as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  bool get _review => widget.seasonNo != null;

  Future<Map<String, dynamic>> _load() async => await widget.api
      .get(_review ? '/api/career/season/result?seasonNo=${widget.seasonNo}' : '/api/career/season/result') as Map<String, dynamic>;

  void _restart() => Navigator.of(context)
      .pushAndRemoveUntil(MaterialPageRoute(builder: (_) => StartGate(api: widget.api)), (_) => false);

  /// 확인 → result에서 path로. 이미 넘어간 상태(STATE_INVALID)면 서버 상태대로 다시 연다.
  Future<void> _ack() async {
    setState(() => _busy = true);
    try {
      await widget.api.post('/api/career/season/ack');
      _restart();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'STATE_INVALID') return _restart();
      setState(() => _busy = false);
      showToast(context, e.code == ApiException.network ? '인터넷에 연결되지 않았어요' : '일시적인 문제가 생겼어요', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    // 연출 중 화면 아무 곳이나 탭하면 즉시 최종 상태(SPEC_UI 2-7, 4-7). "확인"은 언제든 누를 수 있다.
    final mq = MediaQuery.of(context);
    return PopScope(
      canPop: _review,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: _skip ? null : () => setState(() => _skip = true),
        child: MediaQuery(
          data: _skip ? mq.copyWith(disableAnimations: true) : mq,
          child: _body(),
        ),
      ),
    );
  }

  Widget _body() {
    return Builder(
      builder: (context) => Scaffold(
        body: SafeArea(
          child: MaxWidth(
            child: LoadView<Map<String, dynamic>>(
              load: _load,
              builder: (context, r, reload) {
                // N2: 대표팀 대회에 나간 시즌이면 대표팀 결과를 먼저 보여 주고 "정규시즌 결과 보기"로 넘어간다
                if (!_review && r['national'] is Map && !_nationalDone) {
                  return NationalResultView(
                    national: r['national'] as Map<String, dynamic>,
                    onNext: () => setState(() => _nationalDone = true),
                  );
                }
                final c = context.colors;
                final start = r['ovrStart'] as int;
                final end = r['ovrEnd'] as int;
                final attrs = (r['attributes'] as List).cast<Map<String, dynamic>>();
                final top = [...attrs.where((a) => (a['delta'] as int) > 0)]
                  ..sort((a, b) => (b['delta'] as int).compareTo(a['delta'] as int));
                final comps = (r['competitions'] as List).cast<Map<String, dynamic>>();
                final injury = r['injury'];
                return Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.space6, AppSpace.space5, AppSpace.space5),
                        children: [
                          Text(_review ? '${r['seasonLabel']} · ${r['stageLabel']} 시즌 기록' : '${r['stageLabel']} 시즌이 끝났어요',
                              style: AppText.bodySm.copyWith(color: c.g600)),
                          const SizedBox(height: AppSpace.space1),
                          // result-ovr-up: 이전 값에서 새 값까지 카운트업
                          Text.rich(
                            TextSpan(children: [
                              const TextSpan(text: '종합 능력치가 '),
                              WidgetSpan(
                                alignment: PlaceholderAlignment.baseline,
                                baseline: TextBaseline.alphabetic,
                                child: CountUp(from: start, to: end, style: AppText.title.copyWith(color: c.blue)),
                              ),
                              TextSpan(text: end == start ? '를 유지했어요' : '가 됐어요'),
                            ]),
                            style: AppText.title.copyWith(color: c.g900),
                          ),
                          const SizedBox(height: AppSpace.space5),
                          // 수상(2차 3묶음, P23): 우승·개인상이 있으면 먼저 보여 준다
                          if ((r['awards'] as List? ?? []).isNotEmpty) ...[
                            // 번들 C: MVP를 받은 시즌이면 카드 테두리 반짝임 + 폭죽(다시 보기에서는 조용히)
                            Builder(builder: (context) {
                              final mvp = (r['awards'] as List).any((a) => '${(a as Map)['name']}'.contains('MVP'));
                              final card = AppCard(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                if (mvp)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: AppSpace.space2),
                                    child: Text('시즌 MVP에 올랐어요!',
                                        style: AppText.subtitle.copyWith(color: c.gold, fontWeight: FontWeight.w800)),
                                  ),
                                const CardTitle('이번 시즌 수상'),
                                for (final a in (r['awards'] as List).cast<Map<String, dynamic>>())
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: AppSpace.space1),
                                    child: Row(children: [
                                      Icon(a['kind'] == 'TROPHY' ? Icons.emoji_events_rounded : Icons.military_tech_rounded,
                                          color: c.gold, size: 22),
                                      const SizedBox(width: AppSpace.space2),
                                      Expanded(child: Text('${a['name']}', style: AppText.body.copyWith(color: c.g900, fontWeight: FontWeight.w600))),
                                    ]),
                                  ),
                              ]),
                            );
                              if (!mvp || _review) return card;
                              return Stack(children: [
                                ShineBorder(radius: AppRadius.radiusCard, color: c.gold, child: card),
                                const Positioned.fill(child: Fireworks(seed: 3)),
                              ]);
                            }),
                            const SizedBox(height: AppSpace.space3),
                          ],
                          AppCard(
                            child: Column(children: [
                              InfoRow('출전', '${r['games']}경기 · 선발 ${r['starts']}'),
                              InfoRow('득점 · 어시스트', '${r['points']} · ${r['assists']}'),
                              InfoRow('평균 평점', '${r['avgRating'] ?? '-'}'),
                              if (r['teamRank'] != null) InfoRow('팀 순위', '${r['teamRank']}위'),
                              _OvrRow(start: start, end: end),
                              if (top.isNotEmpty)
                                InfoRow('많이 오른 능력치',
                                    '${attributeLabels[(top.first['attribute'] as String).toLowerCase()]} ${top.first['value']} ${signed(top.first['delta'] as int)}'),
                              if (injury != null) InfoRow('부상', injury is Map ? '${injury['label'] ?? injury['type']}' : '$injury', valueColor: c.red),
                              if ((r['earnings'] as num? ?? 0) > 0) InfoRow('이번 시즌 수입', formatWon(r['earnings'] as num)),
                            ]),
                          ),
                          const SizedBox(height: AppSpace.space3),
                          AppCard(
                            index: 1,
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              CardTitle('능력치 변화',
                                  trailing: Text('파란 막대는 집중 육성', style: AppText.caption.copyWith(color: c.g500))),
                              for (var i = 0; i < attrs.length; i++)
                                Row(children: [
                                  Expanded(
                                    child: StatBar(
                                      label: attributeLabels[(attrs[i]['attribute'] as String).toLowerCase()] ?? '',
                                      value: attrs[i]['value'] as int,
                                      highlight: attrs[i]['focus'] == true,
                                      index: i + 2,
                                    ),
                                  ),
                                  SizedBox(width: 52, child: _Delta(attrs[i]['delta'] as int)),
                                ]),
                            ]),
                          ),
                          if (comps.isNotEmpty) ...[
                            const SizedBox(height: AppSpace.space3),
                            AppCard(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                const CardTitle('대회 결과'),
                                for (final comp in comps)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: AppSpace.space2),
                                    child: Row(children: [
                                      CircleAvatar(
                                        radius: 18,
                                        backgroundColor: c.g100,
                                        child: Text((comp['name'] as String).characters.first,
                                            style: AppText.caption.copyWith(color: c.g700)),
                                      ),
                                      const SizedBox(width: AppSpace.space3),
                                      Expanded(
                                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                          Text(comp['name'] as String,
                                              style: AppText.body.copyWith(color: c.g900, fontWeight: FontWeight.w600)),
                                          Text('${comp['teamName']} · ${comp['games']}경기 ${comp['points']}득점 ${comp['assists']}어시스트',
                                              style: AppText.caption.copyWith(color: c.g600)),
                                        ]),
                                      ),
                                      Text('${comp['resultLabel']}',
                                          style: AppText.body.copyWith(color: c.g900, fontWeight: FontWeight.w700)),
                                    ]),
                                  ),
                              ]),
                            ),
                          ],
                          // 번들 B: 자세한 기록(경기당 평균·수비 기록)
                          const SizedBox(height: AppSpace.space3),
                          _DetailCard(r: r),
                          // 번들 B: 이번 시즌 반응(기사 제목 2건 + 댓글 수)
                          FutureBuilder<Map<String, dynamic>?>(
                            future: _reactions,
                            builder: (context, snap) {
                              final stories = ((snap.data?['stories'] as List?) ?? []).cast<Map<String, dynamic>>();
                              if (stories.isEmpty) return const SizedBox.shrink();
                              return Padding(
                                padding: const EdgeInsets.only(top: AppSpace.space3),
                                child: AppCard(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    const CardTitle('이번 시즌 반응'),
                                    for (final s in stories.take(2))
                                      Padding(
                                        padding: const EdgeInsets.symmetric(vertical: AppSpace.space2),
                                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                          Text('${s['headline']}',
                                              style: AppText.body.copyWith(color: c.g900, fontWeight: FontWeight.w600)),
                                          const SizedBox(height: 2),
                                          Text('${s['source']} · 댓글 ${(s['comments'] as List?)?.length ?? 0}개',
                                              style: AppText.caption.copyWith(color: c.g600)),
                                          if ((s['comments'] as List?)?.isNotEmpty ?? false)
                                            Padding(
                                              padding: const EdgeInsets.only(top: AppSpace.space1),
                                              child: Text('“${((s['comments'] as List).first as Map)['body']}”',
                                                  maxLines: 2, overflow: TextOverflow.ellipsis,
                                                  style: AppText.bodySm.copyWith(color: c.g700)),
                                            ),
                                        ]),
                                      ),
                                    Text('홈의 반응 탭에서 모두 볼 수 있어요.', style: AppText.caption.copyWith(color: c.g500)),
                                  ]),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    BottomCta(
                        child: _review
                            ? PrimaryButton(label: '닫기', onPressed: () => Navigator.of(context).pop())
                            : PrimaryButton(label: '확인', loading: _busy, onPressed: _ack)),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// 번들 B: 자세한 기록. 경기당 평균과 수비 기록(스틸·블록)까지.
class _DetailCard extends StatelessWidget {
  final Map<String, dynamic> r;
  const _DetailCard({required this.r});

  @override
  Widget build(BuildContext context) {
    final games = (r['games'] as int?) ?? 0;
    String avg(String k) => games == 0 ? '-' : (((r[k] as num?) ?? 0) / games).toStringAsFixed(1);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const CardTitle('자세한 기록'),
        InfoRow('경기당 득점', avg('points')),
        InfoRow('경기당 리바운드', avg('rebounds')),
        InfoRow('경기당 어시스트', avg('assists')),
        InfoRow('스틸 · 블록', '${r['steals'] ?? 0} · ${r['blocks'] ?? 0}'),
        InfoRow('합계 득점 · 리바운드', '${r['points']} · ${r['rebounds']}'),
      ]),
    );
  }
}

/// N2 대표팀 결과(번들 A). 정규시즌 결과 앞에 한 번 보여 준다.
class NationalResultView extends StatelessWidget {
  final Map<String, dynamic> national;
  final VoidCallback onNext;
  const NationalResultView({super.key, required this.national, required this.onNext});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = national;
    final games = (n['games'] as int?) ?? 0;
    String avg(String k) => games == 0 ? '-' : (((n[k] as num?) ?? 0) / games).toStringAsFixed(1);
    final label = '${n['resultLabel']}';
    final medal = const {'우승', '준우승', '3위'}.contains(label); // 서버 NationalTeam 메달 기준과 같다
    return Column(children: [
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.space6, AppSpace.space5, AppSpace.space5),
          children: [
            Text('${n['teamName']}', style: AppText.bodySm.copyWith(color: c.g600)),
            const SizedBox(height: AppSpace.space1),
            Text('${n['name']}', style: AppText.title.copyWith(color: c.g900)),
            const SizedBox(height: AppSpace.space5),
            Center(
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(color: medal ? c.gold50 : c.blue50, shape: BoxShape.circle),
                child: Icon(medal ? Icons.emoji_events_rounded : Icons.flag_rounded, size: 56, color: medal ? c.gold : c.blue),
              ),
            ),
            const SizedBox(height: AppSpace.space3),
            Center(child: Text(label, style: AppText.title.copyWith(color: medal ? c.g900 : c.g800))),
            if (n['aMatch'] == true)
              Center(child: Text('A매치로 기록돼요', style: AppText.caption.copyWith(color: c.g500))),
            const SizedBox(height: AppSpace.space5),
            AppCard(
              child: Column(children: [
                InfoRow('출전', '$games경기 · 선발 ${n['starts']}'),
                InfoRow('득점 · 리바운드 · 어시스트', '${n['points']} · ${n['rebounds']} · ${n['assists']}'),
                InfoRow('경기당 득점', avg('points')),
                InfoRow('스틸 · 블록', '${n['steals']} · ${n['blocks']}'),
                InfoRow('평균 평점', '${n['avgRating'] ?? '-'}'),
              ]),
            ),
          ],
        ),
      ),
      BottomCta(child: PrimaryButton(label: '정규시즌 결과 보기', onPressed: onNext)),
    ]);
  }
}

class _OvrRow extends StatelessWidget {
  final int start;
  final int end;
  const _OvrRow({required this.start, required this.end});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final d = end - start;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.space2),
      child: Row(children: [
        Text('종합 능력치', style: AppText.body.copyWith(color: c.g600)),
        const Spacer(),
        Text('$start → $end ', style: AppText.body.copyWith(color: c.g900, fontWeight: FontWeight.w700)),
        _Delta(d),
      ]),
    );
  }
}

/// 오르면 빨강 "+N", 내리면 파랑 "-N", 0이면 회색 "변화 없음"(SPEC_UI 4-7).
class _Delta extends StatelessWidget {
  final int d;
  const _Delta(this.d);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Text(
      d == 0 ? '변화 없음' : signed(d),
      textAlign: TextAlign.right,
      style: AppText.caption.copyWith(color: d > 0 ? c.red : (d < 0 ? c.blue : c.g500), fontWeight: FontWeight.w700),
    );
  }
}
