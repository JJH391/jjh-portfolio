import 'package:flutter/material.dart';

import '../models/creation.dart';
import '../models/format.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import '../widgets/avatar_tile.dart';
import '../widgets/common.dart';
import '../widgets/tab_page.dart';
import 'retirement_screen.dart';

/// G1 랭킹 화면(SPEC G1, 부록 D-4, api-spec 12장). 탭: 베스트 5(코트 그래픽) / 랭킹 100(필터 칩) / 나의 기록.
class RankingScreen extends StatefulWidget {
  final ApiClient api;
  final int initialTab;
  const RankingScreen({super.key, required this.api, this.initialTab = 0});

  @override
  State<RankingScreen> createState() => _RankingScreenState();
}

class _RankingScreenState extends State<RankingScreen> {
  late int _tab = widget.initialTab;
  String? _date;
  String _filter = 'all';

  Future<Map<String, dynamic>> _load() async {
    final q = <String>[if (_date != null) 'date=$_date', if (_filter != 'all') 'filter=$_filter'];
    return await widget.api.get('/api/rankings${q.isEmpty ? '' : '?${q.join('&')}'}') as Map<String, dynamic>;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      body: SafeArea(
        child: MaxWidth(
          child: LoadView<Map<String, dynamic>>(
            key: ValueKey('$_date/$_filter'),
            load: _load,
            builder: (context, b, reload) {
              final dates = (b['dates'] as List).cast<Map<String, dynamic>>();
              final mine = (b['mine'] as List).cast<Map<String, dynamic>>();
              return ListView(
                padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.space2, AppSpace.space5, AppSpace.space6),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.chevron_left_rounded),
                      label: const Text('게임으로'),
                    ),
                  ),
                  Text('랭킹', style: AppText.title.copyWith(color: c.g900)),
                  const SizedBox(height: AppSpace.space1),
                  Text('MVP → 최고 OVR → 개인상 → 득점 순 · 매시 정각·30분 갱신', style: AppText.caption.copyWith(color: c.g500)),
                  const SizedBox(height: AppSpace.space4),
                  SegmentedButton<int>(
                    segments: [
                      // 글자 크기 최대(1.3배)에서도 한 줄에 맞게 줄인다(필수 3)
                      const ButtonSegment(value: 0, label: FittedBox(fit: BoxFit.scaleDown, child: Text('베스트 5'))),
                      const ButtonSegment(value: 1, label: FittedBox(fit: BoxFit.scaleDown, child: Text('랭킹 100'))),
                      ButtonSegment(value: 2, label: FittedBox(fit: BoxFit.scaleDown, child: Text('나의 기록 ${mine.length}'))),
                    ],
                    selected: {_tab},
                    showSelectedIcon: false,
                    onSelectionChanged: (v) => setState(() => _tab = v.first),
                  ),
                  const SizedBox(height: AppSpace.space3),
                  if (_tab != 2)
                    Row(children: [
                      DropdownButton<String>(
                        value: b['date'] as String,
                        underline: const SizedBox.shrink(),
                        items: [for (final d in dates) DropdownMenuItem(value: d['date'] as String, child: Text(d['label'] as String))],
                        onChanged: (v) => setState(() => _date = v),
                      ),
                      const Spacer(),
                      Container(width: 8, height: 8, decoration: const BoxDecoration(color: Color(0xFF22A45D), shape: BoxShape.circle)),
                      const SizedBox(width: AppSpace.space1),
                      Flexible(child: Text('${b['aggregatedAt']} 집계', overflow: TextOverflow.ellipsis,
                          style: AppText.caption.copyWith(color: c.g600))),
                    ]),
                  if (_tab == 0) _Best5(api: widget.api, slots:(b['best5'] as List).cast<Map<String, dynamic>>()),
                  if (_tab == 1) ..._top100(context, b),
                  if (_tab == 2) ..._mine(context, mine),
                  const SizedBox(height: AppSpace.space5),
                  Text('기기에서 제출한 기록이라 조작 여부를 완전히 검증하지는 않아요. 공개를 원하지 않는 기록은 문의로 삭제를 요청할 수 있어요.',
                      style: AppText.caption.copyWith(color: c.g500)),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  List<Widget> _top100(BuildContext context, Map<String, dynamic> b) {
    final c = context.colors;
    final rows = (b['top100'] as List).cast<Map<String, dynamic>>();
    const filters = {'all': '전체', 'guard': '가드', 'forward': '포워드', 'center': '센터', 'oneclub': '원클럽맨'};
    return [
      Row(children: [
        Expanded(
          child: Wrap(spacing: AppSpace.space2, children: [
            for (final e in filters.entries)
              ChoiceChip(label: Text(e.value), selected: _filter == e.key, onSelected: (_) => setState(() => _filter = e.key)),
          ]),
        ),
      ]),
      Align(alignment: Alignment.centerRight, child: Text('전체 ${b['total']}명', style: AppText.caption.copyWith(color: c.g500))),
      if (rows.isEmpty)
        const Padding(padding: EdgeInsets.only(top: 40), child: EmptyState(icon: Icons.leaderboard_outlined, art: 'empty_ranking', message: '아직 이 날의 랭킹 기록이 없어요.')),
      for (final (i, r) in rows.indexed)
        _RankRow(entry: r, index: i, onTap: () => showRankingEntrySheet(context, widget.api, r)),
    ];
  }

  List<Widget> _mine(BuildContext context, List<Map<String, dynamic>> mine) {
    final c = context.colors;
    return [
      Text('은퇴한 커리어는 그날 랭킹과 베스트 경쟁에 자동으로 들어가요.', style: AppText.bodySm.copyWith(color: c.g600)),
      const SizedBox(height: AppSpace.space3),
      if (mine.isEmpty)
        const Padding(padding: EdgeInsets.only(top: 40), child: EmptyState(icon: Icons.person_outline_rounded, message: '아직 은퇴한 커리어가 없어요.')),
      for (final (i, m) in mine.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.space3),
          child: AppCard(
            index: i,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('${m['nickname']}', style: AppText.subtitle.copyWith(color: c.g900))),
                Icon(Icons.emoji_events_rounded, color: c.gold, size: 18),
                Text(' ${m['trophies']}', style: AppText.bodySm.copyWith(color: c.g700)),
              ]),
              Text('${m['position']} · ${m['seasons']}시즌 · OVR ${m['peakOvr']}', style: AppText.caption.copyWith(color: c.g500)),
              const SizedBox(height: AppSpace.space2),
              Text('${m['statusText']}', style: AppText.bodySm.copyWith(color: m['registered'] == true ? c.blueInk : c.g600)),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(onPressed: () => _openCareer(m), child: const Text('기록 보기 →')),
              ),
            ]),
          ),
        ),
    ];
  }

  Future<void> _openCareer(Map<String, dynamic> m) async {
    final ok = await showAppSheet<bool>(context, builder: (ctx) {
      final c = ctx.colors;
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.spaceSheetTop, AppSpace.space5, AppSpace.space6),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('커리어를 불러올까요?', style: AppText.subtitle.copyWith(color: c.g900)),
            const SizedBox(height: AppSpace.space3),
            Text('${withJosa('${m['nickname']}', '의', '의')} 은퇴 커리어 요약을 다시 봅니다. 진행 중인 커리어는 바뀌지 않아요.',
                style: AppText.body.copyWith(color: c.g700)),
            const SizedBox(height: AppSpace.space5),
            Row(children: [
              Expanded(child: PrimaryButton(label: '취소', secondary: true, onPressed: () => Navigator.of(ctx).pop(false))),
              const SizedBox(width: AppSpace.space3),
              Expanded(child: PrimaryButton(label: '확인', onPressed: () => Navigator.of(ctx).pop(true))),
            ]),
          ]),
        ),
      );
    });
    if (ok != true || !mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => RetirementScreen(api: widget.api, careerId: m['careerId'] as int),
    ));
  }
}

class _RankRow extends StatelessWidget {
  final Map<String, dynamic> entry;
  final int index;
  final VoidCallback onTap;
  const _RankRow({required this.entry, required this.index, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final mine = entry['mine'] == true;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.space2),
      child: Material(
      color: mine ? c.blue50 : c.card,
      borderRadius: BorderRadius.circular(AppRadius.radiusSm),
      child: InkWell(
      borderRadius: BorderRadius.circular(AppRadius.radiusSm),
      onTap: onTap,
      child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.space3, vertical: AppSpace.space2),
      child: Row(children: [
        SizedBox(width: 32, child: Text('${entry['rank']}', style: AppText.subtitle.copyWith(color: c.g900))),
        AvatarTile(avatarId: entry['avatarId'] as int, name: entry['nickname'] as String, size: 36),
        const SizedBox(width: AppSpace.space3),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${entry['nickname']}', style: AppText.body.copyWith(color: c.g900, fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis),
            Text('${entry['position']} · OVR ${entry['peakOvr']} · 개인상 ${entry['awardCount']}',
                style: AppText.caption.copyWith(color: c.g500)),
          ]),
        ),
        Icon(Icons.emoji_events_rounded, color: c.gold, size: 18),
        Text(' ${entry['mvpCount']}', style: AppText.body.copyWith(color: c.g800, fontWeight: FontWeight.w700)),
      ]),
      ),
      ),
      ),
    );
  }
}

/// 베스트 5: 농구 코트 그래픽 위 포지션별 1위(빈 자리는 비움).
class _Best5 extends StatelessWidget {
  final ApiClient api;
  final List<Map<String, dynamic>> slots;
  const _Best5({required this.api, required this.slots});

  static const _spots = {
    'PG': Offset(.5, .80), 'SG': Offset(.18, .60), 'SF': Offset(.82, .60), 'PF': Offset(.30, .30), 'C': Offset(.70, .26),
  };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: AppSpace.space2),
      AspectRatio(
        aspectRatio: .9,
        child: LayoutBuilder(builder: (context, box) {
          return Stack(children: [
            Positioned.fill(child: CustomPaint(painter: _CourtPainter(line: c.g300, floor: c.gold50))),
            for (final s in slots)
              Positioned(
                left: box.maxWidth * _spots[s['position']]!.dx - 48,
                top: box.maxHeight * _spots[s['position']]!.dy - 40,
                width: 96,
                child: s['entry'] == null
                    ? _Player(slot: s)
                    : InkWell(
                        borderRadius: BorderRadius.circular(AppRadius.radiusSm),
                        onTap: () => showRankingEntrySheet(context, api, s['entry'] as Map<String, dynamic>),
                        child: _Player(slot: s)),
              ),
          ]);
        }),
      ),
      const SizedBox(height: AppSpace.space2),
      Text('그날 포지션별 1위로 뽑혀요. 같은 기록이면 먼저 등록한 선수가 자리를 지켜요.',
          style: AppText.caption.copyWith(color: c.g500)),
    ]);
  }
}

class _Player extends StatelessWidget {
  final Map<String, dynamic> slot;
  const _Player({required this.slot});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final e = slot['entry'] as Map<String, dynamic>?;
    if (e == null) {
      return Column(children: [
        CircleAvatar(radius: 22, backgroundColor: c.g100, child: Text('${slot['position']}', style: AppText.label.copyWith(color: c.g500))),
        const SizedBox(height: 2),
        Text('비어 있음', style: AppText.label.copyWith(color: c.g500)),
      ]);
    }
    return Column(children: [
      Stack(clipBehavior: Clip.none, children: [
        AvatarTile(avatarId: e['avatarId'] as int, name: e['nickname'] as String, size: 48),
        Positioned(
          right: -8,
          top: -6,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(color: c.gold, borderRadius: BorderRadius.circular(8)),
            child: Text('🏆${e['mvpCount']}', style: AppText.label.copyWith(color: Colors.white)),
          ),
        ),
      ]),
      const SizedBox(height: 2),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(color: c.inkNavy, borderRadius: BorderRadius.circular(6)),
        child: Column(children: [
          Text('${e['nickname']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.label.copyWith(color: Colors.white)),
          Text('${e['position']} · ${e['peakOvr']}', style: AppText.label.copyWith(color: Colors.white70)),
        ]),
      ),
    ]);
  }
}

class _CourtPainter extends CustomPainter {
  final Color line;
  final Color floor;
  _CourtPainter({required this.line, required this.floor});

  @override
  void paint(Canvas canvas, Size s) {
    final r = RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(16));
    canvas.drawRRect(r, Paint()..color = floor);
    final p = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRRect(r.deflate(8), p);
    // 골대 쪽(위): 페인트존, 자유투 원, 3점 라인
    final laneW = s.width * .32, laneH = s.height * .36;
    canvas.drawRect(Rect.fromLTWH((s.width - laneW) / 2, 8, laneW, laneH), p);
    canvas.drawCircle(Offset(s.width / 2, 8 + laneH), laneW / 2, p);
    canvas.drawArc(Rect.fromCenter(center: Offset(s.width / 2, 8), width: s.width * .86, height: s.height * 1.1), 0, 3.1416, false, p);
    canvas.drawCircle(Offset(s.width / 2, 8 + s.height * .06), 6, p);
  }

  @override
  bool shouldRepaint(covariant _CourtPainter old) => old.line != line || old.floor != floor;
}

/// 랭킹 선수를 누르면 보이는 기록 시트(베스트 5·랭킹 100·랜딩 Top3 공통). 내 기록이면 은퇴 요약으로 갈 수 있다.
Future<void> showRankingEntrySheet(BuildContext context, ApiClient api, Map<String, dynamic> e) {
  final stats = e['stats'] as Map<String, dynamic>?;
  final games = (e['games'] as int?) ?? 0;
  String perGame(int? total) => total == null || games == 0 ? '-' : (total / games).toStringAsFixed(1);
  const countries = {'KR': '대한민국', 'US': '미국'};
  return showAppSheet<void>(context, builder: (ctx) {
    final c = ctx.colors;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpace.space5, AppSpace.space4, AppSpace.space5, AppSpace.space6),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Align(alignment: Alignment.centerRight, child: SheetCloseButton()),
          Row(children: [
            AvatarTile(avatarId: e['avatarId'] as int, name: '${e['nickname']}', size: 56),
            const SizedBox(width: AppSpace.space3),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${e['rank']}위 · ${e['nickname']}', style: AppText.subtitle.copyWith(color: c.g900)),
                Text('${positions[e['position']] ?? e['position']} · ${countries[e['nationality']] ?? e['nationality']}'
                    '${e['oneClub'] == true ? ' · 원클럽맨' : ''}',
                    style: AppText.caption.copyWith(color: c.g600)),
              ]),
            ),
          ]),
          const SizedBox(height: AppSpace.space4),
          AppCard(
            child: Column(children: [
              InfoRow('MVP · 개인상 · 우승', '${e['mvpCount']} · ${e['awardCount']} · ${e['trophyCount']}'),
              InfoRow('최고 OVR', '${e['peakOvr']}'),
              InfoRow('시즌 · 프로 경기', '${e['seasons']}시즌 · $games경기'),
              InfoRow('프로 통산 득점', '${e['careerPoints']} (경기당 ${perGame(e['careerPoints'] as int?)})'),
              if (stats != null) ...[
                InfoRow('리바운드 · 어시스트', '${stats['rebounds']} · ${stats['assists']}'),
                InfoRow('스틸 · 블록', '${stats['steals']} · ${stats['blocks']}'),
                InfoRow('평균 평점', '${stats['avgRating'] ?? '-'}'),
              ],
            ]),
          ),
          if (e['mine'] == true && e['careerId'] is int) ...[
            const SizedBox(height: AppSpace.space4),
            PrimaryButton(
              label: '내 은퇴 요약 보기',
              onPressed: () {
                Navigator.of(ctx).pop();
                Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => RetirementScreen(api: api, careerId: e['careerId'] as int)));
              },
            ),
          ],
        ]),
      ),
    );
  });
}

/// 랜딩 "오늘의 랭킹 Top3"(SPEC L1). 실패하면 조용히 숨긴다.
class TodayTopCard extends StatelessWidget {
  final ApiClient api;
  const TodayTopCard({super.key, required this.api});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return FutureBuilder<dynamic>(
      future: api.get('/api/rankings/today-top'),
      builder: (context, snap) {
        if (snap.hasError) return const SizedBox.shrink();
        final rows = snap.hasData ? (snap.data as List).cast<Map<String, dynamic>>() : <Map<String, dynamic>>[];
        return AppCard(
          index: 1,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            CardTitle('오늘의 랭킹 Top3',
                trailing: TextButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => RankingScreen(api: api, initialTab: 1))),
                  child: const Text('전체 보기'),
                )),
            if (!snap.hasData) const SkeletonBox(height: 48),
            if (snap.hasData && rows.isEmpty)
              Text('아직 오늘 등록된 기록이 없어요.', style: AppText.bodySm.copyWith(color: c.g500)),
            for (final r in rows)
              InkWell(
                onTap: () => showRankingEntrySheet(context, api, r),
                child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.space2),
                child: Row(children: [
                  SizedBox(width: 24, child: Text('${r['rank']}', style: AppText.body.copyWith(color: c.g900, fontWeight: FontWeight.w700))),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${r['nickname']}', style: AppText.body.copyWith(color: c.g900)),
                      Text('${r['position']} · ${r['nationality']}', style: AppText.caption.copyWith(color: c.g500)),
                    ]),
                  ),
                  Text('MVP ${r['mvpCount']} · OVR ${r['peakOvr']}', style: AppText.caption.copyWith(color: c.g700)),
                ]),
              ),
              ),
          ]),
        );
      },
    );
  }
}
